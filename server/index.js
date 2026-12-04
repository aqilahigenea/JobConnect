'use strict';

require('dotenv').config();

const app = require('./app');
const config = require('./src/config');

app.listen(config.PORT, () => {
  console.log(`JobConnect API berjalan di http://localhost:${config.PORT}`);
});
