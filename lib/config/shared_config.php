<?php
// shared_config.php - Configuration file for both web and mobile applications
// This file is designed to be included by both the React web app and Flutter mobile app

header('Content-Type: application/json');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type, Authorization');

// For preflight requests
if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(200);
    exit();
}

// Environment detection
$environment = getenv('APP_ENV') ?: 'production';

// Configuration
$config = [
    'environment' => $environment,
    'version' => '1.0.0',
    'api' => [
        'base_url' => 'https://harvesttogo.is-great.org/back',
        'timeout' => 30000, // 30 seconds
        'retry_attempts' => 3,
    ],
    'features' => [
        'email_verification' => true,
        'password_reset' => true,
        'remember_me' => true,
    ],
    'smtp' => [
        'host' => 'smtp.gmail.com',
        'port' => 587,
        'username' => 'ripengo.verify@gmail.com',
        // Do not include password here for security reasons
    ],
];

// Return the configuration as JSON
echo json_encode($config);
