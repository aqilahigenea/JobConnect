'use strict';

// Kelas error terstruktur agar route cukup melempar error dengan status HTTP
class AppError extends Error {
  constructor(statusCode, message) {
    super(message);
    this.statusCode = statusCode;
  }
}

// Pembungkus route async supaya error otomatis diteruskan ke errorHandler
function asyncHandler(fn) {
  return function wrappedHandler(req, res, next) {
    Promise.resolve(fn(req, res, next)).catch(next);
  };
}

// Parsing integer positif dari parameter/query/body
function parsePositiveInt(value) {
  if (value === undefined || value === null || value === '') {
    return null;
  }
  const num = Number(value);
  if (!Number.isInteger(num) || num <= 0) {
    return null;
  }
  return num;
}

module.exports = {
  AppError,
  asyncHandler,
  parsePositiveInt,
};
