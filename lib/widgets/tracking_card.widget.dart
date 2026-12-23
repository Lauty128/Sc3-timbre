import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../models/seguimiento.model.dart';
import '../utils/index.utils.dart';

class TrackingCard extends StatelessWidget {
  final TimbreTracking tracking;
  final String nombre;
  final bool esEmisor;
  final double distanciaLlegada;
  final Color colorActivo;
  final Color colorPendiente;
  final Color colorFinalizado;
  final VoidCallback? onAceptar;
  final VoidCallback? onRechazar;
  final VoidCallback? onCancelar;
  final VoidCallback? onEliminar;

  const TrackingCard({
    super.key,
    required this.tracking,
    required this.nombre,
    required this.esEmisor,
    required this.distanciaLlegada,
    required this.colorActivo,
    required this.colorPendiente,
    required this.colorFinalizado,
    this.onAceptar,
    this.onRechazar,
    this.onCancelar,
    this.onEliminar,
  });

  bool get _esPendiente => tracking.aceptado == 0;
  bool get _llego =>
      !_esPendiente && tiempoRelativo(tracking.fechaLlegada).isNotEmpty;

  Color get _accentColor {
    if (_esPendiente) return colorPendiente;
    if (_llego) return colorFinalizado;
    return colorActivo;
  }

  /// Oscurece suavemente el color de acento para garantizar contraste sobre fondo claro.
  Color get _accentTextColor =>
      Color.lerp(_accentColor, const Color(0xFF111827), 0.35)!;

  @override
  Widget build(BuildContext context) {
    Widget card = Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 4, color: _accentColor),
              Expanded(
                child: _esPendiente ? _buildPendingBody() : _buildActiveBody(),
              ),
            ],
          ),
        ),
      ),
    );

    if (_llego) {
      card = card
          .animate(
            onPlay:
                (controller) =>
                    controller.repeat(period: const Duration(seconds: 3)),
          )
          .rotate(begin: 0, end: -0.003, duration: 20.ms)
          .then()
          .rotate(begin: -0.003, end: 0.003, duration: 20.ms)
          .then()
          .rotate(begin: 0.003, end: -0.003, duration: 20.ms)
          .then()
          .rotate(begin: -0.003, end: 0.003, duration: 20.ms)
          .then()
          .rotate(begin: 0.003, end: 0, duration: 20.ms)
          .then(delay: const Duration(seconds: 2));
    }

    return card;
  }

  /// Tarjeta compacta para solicitudes pendientes (enviadas o recibidas).
  Widget _buildPendingBody() {
    final String subtitulo =
        esEmisor ? 'Esperando respuesta' : 'Solicitud recibida';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  nombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF111827),
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: _accentColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Pendiente · $subtitulo',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF6B7280),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (esEmisor)
            _buildCancelButton()
          else
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildSquareActionButton(
                  icon: Icons.close,
                  tooltip: 'Rechazar',
                  backgroundColor: const Color(0xFFFEF2F2),
                  borderColor: const Color(0xFFFECACA),
                  iconColor: const Color(0xFFB91C1C),
                  onTap: onRechazar,
                ),
                const SizedBox(width: 8),
                _buildSquareActionButton(
                  icon: Icons.check,
                  tooltip: 'Aceptar',
                  backgroundColor: const Color(0xFFF0FDF4),
                  borderColor: const Color(0xFFBBF7D0),
                  iconColor: const Color(0xFF15803D),
                  onTap: onAceptar,
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// Tarjeta más completa pero acotada para seguimientos activos o finalizados.
  Widget _buildActiveBody() {
    final String textoDistancia = formatearDistancia(
      tracking.distancia,
      distanciaLlegada,
    );
    final String textoActualizacion = tiempoRelativo(tracking.actualizacion);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  nombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF111827),
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _buildStatusPill(_llego ? 'Llegó' : 'Activo'),
              const SizedBox(width: 4),
              Tooltip(
                message: 'Eliminar seguimiento',
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: onEliminar,
                    child: const Padding(
                      padding: EdgeInsets.all(6),
                      child: Icon(
                        Icons.delete_outline,
                        size: 22,
                        color: Color(0xFFDC2626),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 14, thickness: 1, color: Color(0xFFF3F4F6)),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Distancia',
                      style: TextStyle(
                        color: Color(0xFF6B7280),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(
                          _llego
                              ? Icons.check_circle_outline
                              : Icons.near_me_outlined,
                          size: 16,
                          color: _accentTextColor,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            textoDistancia,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color:
                                  _llego
                                      ? _accentTextColor
                                      : const Color(0xFF111827),
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (textoActualizacion.isNotEmpty) ...[
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      'Actualización',
                      style: TextStyle(
                        color: Color(0xFF6B7280),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.schedule,
                          size: 13,
                          color: Color(0xFF9CA3AF),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          textoActualizacion,
                          style: const TextStyle(
                            color: Color(0xFF4B5563),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusPill(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: _accentColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: _accentColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: _accentTextColor,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCancelButton() {
    return Material(
      color: const Color(0xFFFEF2F2),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onCancelar,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFFECACA)),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.close, size: 14, color: Color(0xFFB91C1C)),
              SizedBox(width: 4),
              Text(
                'Cancelar',
                style: TextStyle(
                  color: Color(0xFFB91C1C),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSquareActionButton({
    required IconData icon,
    required String tooltip,
    required Color backgroundColor,
    required Color borderColor,
    required Color iconColor,
    required VoidCallback? onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor),
            ),
            child: Icon(icon, size: 18, color: iconColor),
          ),
        ),
      ),
    );
  }
}
