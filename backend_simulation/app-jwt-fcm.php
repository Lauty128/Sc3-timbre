<?php
/**
 * Módulo de Configuración y Utilidades de Firebase Cloud Messaging (FCM v1).
 * 
 * Este archivo centraliza la lógica de autenticación JWT de Google, las
 * configuraciones y expone funciones flexibles para el envío de notificaciones.
 */

// =========================================================================
// CONFIGURACIÓN CENTRAL
// =========================================================================

// Ruta física al archivo JSON de cuenta de servicio descargado desde Firebase Console
define('FCM_SERVICE_ACCOUNT_PATH', __DIR__ . '/firebase-service-account.json');

// Scope de acceso para Firebase Messaging
define('FCM_GOOGLE_SCOPE', 'https://www.googleapis.com/auth/firebase.messaging');


// =========================================================================
// FUNCIONES DE AUTENTICACIÓN GOOGLE OAUTH2 (JWT)
// =========================================================================

/**
 * Genera un Access Token temporal de Google OAuth2 usando la cuenta de servicio.
 * Utiliza OpenSSL de forma nativa sin requerir dependencias de Composer.
 * 
 * @return string|false Access Token o false en caso de error.
 */
function fcmObtenerAccessToken()
{
    if (!file_exists(FCM_SERVICE_ACCOUNT_PATH)) {
        scLogText('fcm-error', "Archivo de credenciales Firebase no encontrado en: " . FCM_SERVICE_ACCOUNT_PATH);
        return false;
    }

    $serviceAccount = json_decode(file_get_contents(FCM_SERVICE_ACCOUNT_PATH), true);
    if (!$serviceAccount || !isset($serviceAccount['client_email']) || !isset($serviceAccount['private_key'])) {
        scLogText('fcm-error', "El archivo de credenciales Firebase tiene un formato inválido.");
        return false;
    }

    $clientEmail = $serviceAccount['client_email'];
    $privateKey = $serviceAccount['private_key'];

    // Header del JWT
    $header = json_encode(['alg' => 'RS256', 'typ' => 'JWT']);
    
    // Payload (Claim Set) con expiración de 1 hora
    $time = time();
    $payload = json_encode([
        'iss' => $clientEmail,
        'scope' => FCM_GOOGLE_SCOPE,
        'aud' => 'https://oauth2.googleapis.com/token',
        'exp' => $time + 3600,
        'iat' => $time
    ]);

    // Codificación segura Base64Url
    $base64UrlHeader = str_replace(['+', '/', '='], ['-', '_', ''], base64_encode($header));
    $base64UrlPayload = str_replace(['+', '/', '='], ['-', '_', ''], base64_encode($payload));

    // Firmar digitalmente con RS256
    $signature = '';
    $dataToSign = $base64UrlHeader . '.' . $base64UrlPayload;
    $success = openssl_sign($dataToSign, $signature, $privateKey, OPENSSL_ALGO_SHA256);

    if (!$success) {
        scLogText('fcm-error', "Fallo al firmar el JWT con OpenSSL.");
        return false;
    }

    $base64UrlSignature = str_replace(['+', '/', '='], ['-', '_', ''], base64_encode($signature));
    $jwt = $dataToSign . '.' . $base64UrlSignature;

    // Intercambiar el JWT por el Access Token de Google
    $tokenUrl = 'https://oauth2.googleapis.com/token';
    $postParams = [
        'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
        'assertion' => $jwt
    ];

    $ch = curl_init();
    curl_setopt($ch, CURLOPT_URL, $tokenUrl);
    curl_setopt($ch, CURLOPT_POST, true);
    curl_setopt($ch, CURLOPT_RETURNTRANSFER, true);
    curl_setopt($ch, CURLOPT_POSTFIELDS, http_build_query($postParams));
    curl_setopt($ch, CURLOPT_SSL_VERIFYPEER, true);

    $response = curl_exec($ch);
    $httpCode = curl_getinfo($ch, CURLINFO_HTTP_CODE);
    curl_close($ch);

    if ($httpCode === 200) {
        $json = json_decode($response, true);
        return $json['access_token'] ?? false;
    }

    scLogText('fcm-error', "Error HTTP $httpCode obteniendo Access Token. Respuesta: $response");
    return false;
}


// =========================================================================
// FUNCIONES DE ENVÍO DE NOTIFICACIONES PUSH
// =========================================================================

/**
 * Envía una notificación directamente a un token de dispositivo de destino.
 * 
 * @param string $tokenDestino Token de FCM del dispositivo.
 * @param string $titulo Título de la notificación.
 * @param string $cuerpo Cuerpo/Mensaje de la notificación.
 * @param array $data Opcional. Datos clave-valor a adjuntar (ej. payload para la app).
 * @return bool True si se envió con éxito, False en caso contrario.
 */
function fcmEnviarDirecto($tokenDestino, $titulo, $cuerpo, $data = [])
{
    if (empty($tokenDestino) || empty($titulo) || empty($cuerpo)) {
        return false;
    }

    if (!file_exists(FCM_SERVICE_ACCOUNT_PATH)) {
        scLogText('fcm-error', "Cuenta de servicio Firebase no configurada.");
        return false;
    }

    $serviceAccount = json_decode(file_get_contents(FCM_SERVICE_ACCOUNT_PATH), true);
    $projectId = $serviceAccount['project_id'] ?? null;

    if (empty($projectId)) {
        scLogText('fcm-error', "project_id no encontrado en la cuenta de servicio.");
        return false;
    }

    // 1. Obtener el Access Token
    $accessToken = fcmObtenerAccessToken();
    if (!$accessToken) {
        return false;
    }

    // 2. Formatear el payload de datos (FCM requiere que todos los valores en 'data' sean strings)
    $stringDataPayload = [];
    if (is_array($data)) {
        foreach ($data as $key => $value) {
            $stringDataPayload[$key] = strval($value);
        }
    }

    // 3. Construir la estructura oficial FCM v1
    $message = [
        'message' => [
            'token' => $tokenDestino,
            'notification' => [
                'title' => $titulo,
                'body' => $cuerpo
            ]
        ]
    ];

    if (!empty($stringDataPayload)) {
        $message['message']['data'] = $stringDataPayload;
    }

    // 4. Enviar a Google FCM Endpoint
    $url = "https://fcm.googleapis.com/v1/projects/{$projectId}/messages:send";
    $headers = [
        'Authorization: Bearer ' . $accessToken,
        'Content-Type: application/json'
    ];

    $ch = curl_init();
    curl_setopt($ch, CURLOPT_URL, $url);
    curl_setopt($ch, CURLOPT_POST, true);
    curl_setopt($ch, CURLOPT_HTTPHEADER, $headers);
    curl_setopt($ch, CURLOPT_RETURNTRANSFER, true);
    curl_setopt($ch, CURLOPT_POSTFIELDS, json_encode($message));
    curl_setopt($ch, CURLOPT_SSL_VERIFYPEER, true);

    $response = curl_exec($ch);
    $httpCode = curl_getinfo($ch, CURLINFO_HTTP_CODE);
    curl_close($ch);

    if ($httpCode === 200) {
        return true;
    }

    scLogText('fcm-error', "Error HTTP $httpCode al enviar a FCM. Respuesta: $response");
    return false;
}

/**
 * Envía una notificación a un usuario buscando su token FCM de manera dinámica en la base de datos.
 * Integra el framework personalizado del proyecto (BDObject, ScBDParameters).
 * 
 * @param int|string $idUsuario El ID del usuario destino.
 * @param string $titulo Título de la notificación.
 * @param string $cuerpo Cuerpo de la notificación.
 * @param array $data Opcional. Datos clave-valor extra.
 * @param string $tabla Opcional. Nombre de la tabla a consultar (defecto: 'gen_personas').
 * @param string $campoToken Opcional. Campo donde se guarda el token (defecto: 'fcm_token').
 * @param string $campoId Opcional. Nombre de la columna ID (defecto: 'id').
 * @return bool True si se encuentra el token y se envía con éxito.
 */
function fcmEnviarAUsuario($idUsuario, $titulo, $cuerpo, $data = [], $tabla = 'gen_personas', $campoToken = 'fcm_token', $campoId = 'id')
{
    if (empty($idUsuario)) {
        return false;
    }

    // Sanitizar nombres de tablas y campos para prevenir Inyección SQL en identificadores dinámicos
    $tabla = preg_replace('/[^a-zA-Z0-9_]/', '', $tabla);
    $campoToken = preg_replace('/[^a-zA-Z0-9_]/', '', $campoToken);
    $campoId = preg_replace('/[^a-zA-Z0-9_]/', '', $campoId);

    try {
        $sql = "SELECT $campoToken FROM $tabla WHERE $campoId = ? LIMIT 1";

        $params = new ScBDParameters();
        $params->agregarInt(intval($idUsuario));

        $bd = new BDObject();
        $bd->execQueryPrepare($sql, $params);

        if ($bd->getAffectedRows() == 0) {
            $bd->close();
            scLogText('fcm-error', "Usuario ID $idUsuario no encontrado en la tabla $tabla.");
            return false;
        }

        $row = $bd->getRow();
        $bd->close();

        $tokenDestino = $row[$campoToken] ?? null;

        if (empty($tokenDestino)) {
            scLogText('fcm-error', "El usuario ID $idUsuario no posee un token FCM registrado en la columna $campoToken.");
            return false;
        }

        // Delegar el envío al token obtenido
        return fcmEnviarDirecto($tokenDestino, $titulo, $cuerpo, $data);

    } catch (Exception $e) {
        scLogText('fcm-error', "Excepción al buscar token en BD: " . $e->getMessage());
        return false;
    }
}
