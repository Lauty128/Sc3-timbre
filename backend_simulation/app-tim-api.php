<?php
/**
 * Simulación del Backend PHP centralizado (app-tim-api.php).
 * 
 * Se conecta con el módulo de notificaciones 'app-jwt-fcm.php' para registrar
 * tokens en la base de datos o enviar notificaciones push.
 */

// Incluir el módulo modular de FCM
require_once __DIR__ . '/app-jwt-fcm.php';

/**
 * @Public
 * Registra el token de FCM del usuario en la base de datos.
 * 
 * @param array $xaParams ['idusuario' => int, 'token' => string]
 * @return array
 */
function timRegistrarTokenFcm($xaParams)
{
    $aResult = getAjaxResponseArray("timRegistrarTokenFcm");
    
    $idUsuario = getArrayValue($xaParams, "idusuario");
    $token = getArrayValue($xaParams, "token");

    if (esVacio($idUsuario) || esVacio($token)) {
        http_response_code(400);
        $aResult['status'] = 'error';
        $aResult['message'] = 'Faltan parámetros requeridos: idusuario o token.';
        return $aResult;
    }

    try {
        // Registra el token en la tabla estándar 'gen_personas'
        $sql = "UPDATE gen_personas SET fcm_token = ? WHERE id = ?";
        
        $params = new ScBDParameters();
        $params->agregarString($token);
        $params->agregarInt(intval($idUsuario));

        $bd = new BDObject();
        $bd->execQueryPrepare($sql, $params);
        $bd->close();

        http_response_code(200);
        $aResult['status'] = 'success';
        $aResult['data'] = true;
        $aResult['message'] = 'Token FCM registrado correctamente.';
    } catch (Exception $e) {
        http_response_code(500);
        $aResult['status'] = 'error';
        $aResult['message'] = 'Error al registrar token FCM: ' . $e->getMessage();
    }

    return $aResult;
}

/**
 * @Public
 * Envía una notificación push FCM v1. Soporta tanto el envío directo a un token
 * como la búsqueda dinámica del token en base de datos indicando la tabla y campos.
 * 
 * @param array $xaParams [
 *   'token_destino'     => string (opcional),
 *   'idusuario_destino' => int/string (opcional si se provee token_destino),
 *   'titulo'            => string,
 *   'cuerpo'            => string,
 *   'payload'           => string (JSON opcional),
 *   'tabla'             => string (opcional, defecto 'gen_personas'),
 *   'campo_token'       => string (opcional, defecto 'fcm_token'),
 *   'campo_id'          => string (opcional, defecto 'id')
 * ]
 * @return array
 */
function timEnviarNotificacionFcm($xaParams)
{
    $aResult = getAjaxResponseArray("timEnviarNotificacionFcm");

    $tokenDestino = getArrayValue($xaParams, "token_destino");
    $idUsuarioDestino = getArrayValue($xaParams, "idusuario_destino");
    
    $titulo = getArrayValue($xaParams, "titulo");
    $cuerpo = getArrayValue($xaParams, "cuerpo");
    $payloadJson = getArrayValue($xaParams, "payload");

    // Parámetros de consulta dinámica opcionales
    $tabla = getArrayValue($xaParams, "tabla") ?: 'gen_personas';
    $campoToken = getArrayValue($xaParams, "campo_token") ?: 'fcm_token';
    $campoId = getArrayValue($xaParams, "campo_id") ?: 'id';

    if (esVacio($titulo) || esVacio($cuerpo)) {
        http_response_code(400);
        $aResult['status'] = 'error';
        $aResult['message'] = 'Faltan parámetros requeridos: titulo o cuerpo.';
        return $aResult;
    }

    // Decodificar el payload JSON de datos adicionales si existe
    $dataPayload = [];
    if (!esVacio($payloadJson)) {
        $decoded = json_decode($payloadJson, true);
        if (is_array($decoded)) {
            $dataPayload = $decoded;
        }
    }

    $enviado = false;

    // Decidir la estrategia de envío según los parámetros provistos
    if (!esVacio($tokenDestino)) {
        // Caso A: Envío directo a token especificado (no requiere consultar BD)
        $enviado = fcmEnviarDirecto($tokenDestino, $titulo, $cuerpo, $dataPayload);
    } else if (!esVacio($idUsuarioDestino)) {
        // Caso B: Envío consultando dinámicamente la base de datos
        $enviado = fcmEnviarAUsuario(
            $idUsuarioDestino, 
            $titulo, 
            $cuerpo, 
            $dataPayload, 
            $tabla, 
            $campoToken, 
            $campoId
        );
    } else {
        http_response_code(400);
        $aResult['status'] = 'error';
        $aResult['message'] = 'Debes proporcionar "token_destino" o "idusuario_destino" para realizar el envío.';
        return $aResult;
    }

    if ($enviado) {
        http_response_code(200);
        $aResult['status'] = 'success';
        $aResult['data'] = true;
        $aResult['message'] = 'Notificación enviada correctamente.';
    } else {
        http_response_code(500);
        $aResult['status'] = 'error';
        $aResult['message'] = 'Fallo en el servicio de Firebase al procesar el envío de la notificación.';
    }

    return $aResult;
}
