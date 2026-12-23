import 'package:flutter/material.dart';

class PoliticaPrivacidadScreen extends StatelessWidget {
  const PoliticaPrivacidadScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color.fromRGBO(44, 45, 139, 1);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: primaryColor,
        title: const Text(
          'Política de Privacidad',
          style: TextStyle(color: Colors.white),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Política de Privacidad',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: primaryColor,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Aplicación: Timbre (com.sc3.timbre)\nÚltima actualización: 22 de diciembre de 2026',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
              ),
              const Divider(height: 28),
              const Text(
                'Esta Política de Privacidad describe cómo SC3 - Ing. Marcos Casamayor recopila, utiliza, protege y elimina la información personal de los usuarios de la aplicación móvil Timbre (com.sc3.timbre).',
                style: TextStyle(fontSize: 15, height: 1.5),
              ),
              _sectionTitle('1. Información que recopilamos'),
              _subTitle('A. Datos de ubicación (primer plano y encuentros activos)'),
              const Text(
                'Para coordinar encuentros con los contactos que elijas y calcular distancias estimadas en tiempo real, Timbre accede a la ubicación precisa de tu dispositivo con tu autorización expresa:\n\n'
                '• Permiso mientras la app está en uso: solo solicitamos permiso de ubicación en primer plano.\n'
                '• Servicio en primer plano durante encuentros activos: únicamente cuando iniciás o aceptás un encuentro activo, Timbre ejecuta un servicio en primer plano con una notificación fija visible en la barra de estado para seguir actualizando la distancia aunque minimices la app o bloquees la pantalla.\n'
                '• Detención automática y control del usuario: el servicio se detiene automáticamente cuando el encuentro finaliza o se elimina, al cerrar sesión, o en cualquier momento si tocás "Detener" dentro de la app.\n\n'
                'Importante: Timbre NO solicita ubicación en segundo plano permanente ni recopila tu ubicación cuando no hay un encuentro activo.',
                style: TextStyle(fontSize: 15, height: 1.5),
              ),
              _subTitle('B. Lista de contactos'),
              const Text(
                'Con tu autorización expresa (solo lectura), Timbre consulta los números de teléfono de tu agenda mediante conexión cifrada (HTTPS) únicamente para identificar cuáles de tus contactos también utilizan la aplicación. No modificamos tu agenda ni compartimos tus contactos con terceros.',
                style: TextStyle(fontSize: 15, height: 1.5),
              ),
              _subTitle('C. Número de teléfono e identificadores del dispositivo'),
              const Text(
                '• Número de teléfono: se utiliza para autenticar tu cuenta mediante código de verificación e identificarte frente a tus contactos.\n'
                '• Token de notificaciones push (Firebase Cloud Messaging) e identificador de instalación: se utilizan únicamente para enviarte avisos sobre solicitudes de encuentro y llegadas.',
                style: TextStyle(fontSize: 15, height: 1.5),
              ),
              _sectionTitle('2. Uso de la información'),
              const Text(
                '• Crear, autenticar y administrar tu cuenta en Timbre.\n'
                '• Identificar contactos registrados para coordinar encuentros.\n'
                '• Calcular y mostrar la distancia estimada durante encuentros activos (incluyendo mediante servicio en primer plano con notificación visible mientras el encuentro está en curso).\n'
                '• Enviar notificaciones push mediante Firebase Cloud Messaging (Google).\n'
                '• Garantizar el correcto funcionamiento y la seguridad del servicio.',
                style: TextStyle(fontSize: 15, height: 1.5),
              ),
              _sectionTitle('3. Compartido de datos con terceros'),
              const Text(
                'No vendemos, alquilamos ni compartimos tus datos personales, contactos ni ubicación con terceros con fines comerciales o publicitarios. Durante un encuentro activo y aceptado, tu ubicación se procesa en nuestros servidores únicamente para informar la distancia estimada al contacto participante. Para notificaciones push utilizamos Firebase Cloud Messaging (Google).',
                style: TextStyle(fontSize: 15, height: 1.5),
              ),
              _sectionTitle('4. Control del usuario y eliminación de cuenta'),
              const Text(
                '• Permisos del dispositivo: podés revocar los permisos de ubicación, contactos o notificaciones en cualquier momento desde los ajustes de tu dispositivo.\n'
                '• Eliminación desde la app: podés eliminar tu cuenta y todos tus datos de forma permanente desde Configuración → Eliminar mi cuenta.\n'
                '• Solicitud por correo: si ya desinstalaste la app, podés solicitar la eliminación completa escribiendo a info@sc3.com.ar indicando el número de teléfono registrado.',
                style: TextStyle(fontSize: 15, height: 1.5),
              ),
              _sectionTitle('5. Seguridad de los datos'),
              const Text(
                'Toda la comunicación entre la aplicación Timbre y nuestros servidores se realiza mediante conexiones cifradas (HTTPS) y aplicamos medidas técnicas y organizativas para proteger tu información.',
                style: TextStyle(fontSize: 15, height: 1.5),
              ),
              _sectionTitle('6. Contacto'),
              const Text(
                'Responsable: SC3 - Ing. Marcos Casamayor\n'
                'Correo electrónico: info@sc3.com.ar\n'
                'Sitio web: https://www.sc3.com.ar',
                style: TextStyle(fontSize: 15, height: 1.5),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.bold,
          color: Color.fromRGBO(44, 45, 139, 1),
        ),
      ),
    );
  }

  static Widget _subTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
