const express = require('express');
const bodyParser = require('body-parser');
const cors = require('cors');
require('dotenv').config();
const mpesaRoutes = require('./routes/mpesa');

const app = express();
const PORT = 3000;

app.use(cors());
app.use(bodyParser.json());
app.use(bodyParser.urlencoded({ extended: true }));

app.use('/mpesa', mpesaRoutes);

app.get('/', (req, res) => {
    res.send('M-Pesa STK Push Backend is running!');
});

app.listen(PORT, () => console.log(`Server running on http://localhost:${PORT}`));
