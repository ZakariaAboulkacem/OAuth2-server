const express = require('express');
const mysql = require('mysql2/promise');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const cors = require('cors');
require('dotenv').config();

const app = express();
app.use(express.json());
app.use(express.urlencoded({ extended: true }));
app.use(cors());

// Configuration du Pool de connexions MySQL
const pool = mysql.createPool({
  host: process.env.DB_HOST || 'localhost',
  user: process.env.DB_USER || 'root',
  password: process.env.DB_PASSWORD || '',
  database: process.env.DB_NAME || 'oauth2_db',
  waitForConnections: true,
  connectionLimit: 10,
  queueLimit: 0
});

// Initialiser la base de données au démarrage (Création conditionnelle de la DB gérée autrement si la base 'oauth2_db' n'existe pas, voir les instructions séparées)
async function initDB() {
  try {
    // Si la DB existe déjà ou a été créée par l'utilisateur, on connecte la table
    const connection = await pool.getConnection();
    await connection.query(`
      CREATE TABLE IF NOT EXISTS users (
        id INT AUTO_INCREMENT PRIMARY KEY,
        username VARCHAR(255) UNIQUE NOT NULL,
        password VARCHAR(255) NOT NULL,
        name VARCHAR(255) NOT NULL,
        refresh_token VARCHAR(255)
      )
    `);
    await connection.query(`
      CREATE TABLE IF NOT EXISTS bmi_history (
        id INT AUTO_INCREMENT PRIMARY KEY,
        user_id INT NOT NULL,
        weight DOUBLE NOT NULL,
        height DOUBLE NOT NULL,
        bmi DOUBLE NOT NULL,
        category VARCHAR(50),
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (user_id) REFERENCES users(id)
      )
    `);
    connection.release();
    console.log('Database table `users` ensure exists!');
  } catch (error) {
    console.error('Failed to initialize database. Ensure the DB user can connect and the database "oauth2_db" exists!', error.message);
  }
}

initDB();

const JWT_SECRET = process.env.JWT_SECRET || 'super_secret_jwt_key_please_change';
const JWT_REFRESH_SECRET = process.env.JWT_REFRESH_SECRET || 'super_secret_refresh_key_please_change';

// Route: Inscription / Enregistrement
app.post('/oauth/signup', async (req, res) => {
  const { username, password, name } = req.body;
  
  if (!username || !password || !name) {
    return res.status(400).json({ error: 'Missing required fields' });
  }

  try {
    const hashedPassword = await bcrypt.hash(password, 10);
    const [result] = await pool.query(
      'INSERT INTO users (username, password, name) VALUES (?, ?, ?)',
      [username, hashedPassword, name]
    );
    res.status(201).json({ message: 'User created successfully', id: result.insertId });
  } catch (error) {
    if (error.code === 'ER_DUP_ENTRY') {
      return res.status(409).json({ error: 'Username already exists' });
    }
    console.error(error);
    res.status(500).json({ error: 'Internal server error' });
  }
});

// Route: OAuth2 Token (Login password ou rafraichissement)
app.post('/oauth/token', async (req, res) => {
  const authHeader = req.headers.authorization;
  if (!authHeader || !authHeader.startsWith('Basic ')) {
    return res.status(401).json({ error: 'Basic authentication required' });
  }
  
  const grantType = req.body.grant_type;

  if (grantType === 'password') {
    const { username, password } = req.body;
    
    try {
      const [rows] = await pool.query('SELECT * FROM users WHERE username = ?', [username]);
      if (rows.length === 0) {
        return res.status(401).json({ error: 'Invalid credentials' });
      }

      const user = rows[0];
      const isValid = await bcrypt.compare(password, user.password);
      
      if (!isValid) {
        return res.status(401).json({ error: 'Invalid credentials' });
      }

      const accessToken = jwt.sign({ id: user.id, username: user.username }, JWT_SECRET, { expiresIn: '1h' });
      const refreshToken = jwt.sign({ id: user.id }, JWT_REFRESH_SECRET, { expiresIn: '7d' });

      await pool.query('UPDATE users SET refresh_token = ? WHERE id = ?', [refreshToken, user.id]);

      console.log('--- GENERATED TOKENS for USER:', user.username, '---');
      console.log('ACCESS TOKEN:', accessToken);
      console.log('REFRESH TOKEN:', refreshToken);
      console.log('----------------------------------------------------');

      res.status(200).json({
        access_token: accessToken,
        refresh_token: refreshToken,
        expires_in: 3600,
        token_type: 'Bearer'
      });
    } catch (error) {
      console.error(error);
      res.status(500).json({ error: 'Internal server error' });
    }
  } else if (grantType === 'refresh_token') {
    const refreshToken = req.body.refresh_token;
    
    if (!refreshToken) {
      return res.status(400).json({ error: 'Refresh token required' });
    }

    try {
      const payload = jwt.verify(refreshToken, JWT_REFRESH_SECRET);
      
      const [rows] = await pool.query('SELECT * FROM users WHERE id = ? AND refresh_token = ?', [payload.id, refreshToken]);
      if (rows.length === 0) {
        return res.status(401).json({ error: 'Invalid refresh token' });
      }
      
      const user = rows[0];
      
      const newAccessToken = jwt.sign({ id: user.id, username: user.username }, JWT_SECRET, { expiresIn: '1h' });
      const newRefreshToken = jwt.sign({ id: user.id }, JWT_REFRESH_SECRET, { expiresIn: '7d' });

      await pool.query('UPDATE users SET refresh_token = ? WHERE id = ?', [newRefreshToken, user.id]);

      res.status(200).json({
        access_token: newAccessToken,
        refresh_token: newRefreshToken,
        expires_in: 3600,
        token_type: 'Bearer'
      });
    } catch (error) {
       console.error(error);
       return res.status(401).json({ error: 'Invalid or expired refresh token' });
    }
  } else {
     return res.status(400).json({ error: 'Unsupported grant_type' });
  }
});

// Middleware pour la vérification JWT
const authenticateToken = (req, res, next) => {
  const authHeader = req.headers.authorization;
  const token = authHeader && authHeader.split(' ')[1]; // Bearer TOKEN

  if (!token) return res.sendStatus(401);

  jwt.verify(token, JWT_SECRET, (err, user) => {
    if (err) return res.sendStatus(403);
    req.user = user;
    next();
  });
};

// Route: API Privée
app.get('/secret', authenticateToken, (req, res) => {
  // Le client s'attend uniquement à une réponse 200 s'il est authentifié correctement
  res.status(200).json({
    message: 'Vous êtes maintenant dans la zone secrète MySQL!',
    user: req.user
  });
});

// BMI History Endpoints
app.post('/api/bmi', authenticateToken, async (req, res) => {
  const { weight, height, bmi, category } = req.body;
  if (!weight || !height || !bmi) {
    return res.status(400).json({ error: 'Missing BMI details' });
  }

  try {
    await pool.query(
      'INSERT INTO bmi_history (user_id, weight, height, bmi, category) VALUES (?, ?, ?, ?, ?)',
      [req.user.id, weight, height, bmi, category]
    );
    res.status(201).json({ message: 'BMI recorded successfully' });
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: 'Internal server error' });
  }
});

app.get('/api/bmi', authenticateToken, async (req, res) => {
  try {
    const [rows] = await pool.query(
      'SELECT * FROM bmi_history WHERE user_id = ? ORDER BY created_at DESC',
      [req.user.id]
    );
    res.status(200).json(rows);
  } catch (error) {
    console.error(error);
    res.status(500).json({ error: 'Internal server error' });
  }
});

const PORT = process.env.PORT || 3000;
app.listen(PORT, () => {
  console.log(`OAuth2 MySQL Server is running on port ${PORT}`);
});
