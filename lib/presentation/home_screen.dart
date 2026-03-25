import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:ui'; // Añadido para ImageFilter
import '../logic/conversational_provider.dart';
import 'dart:convert';
import '../main.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const Icon(Icons.menu),
        title: const Text("Asistente de Recaudación"),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            onPressed: () {},
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Consumer<ConversationalProvider>(
            builder: (context, provider, child) {
              final isIdle = provider.state == ConversationalState.initial ||
                  provider.state == ConversationalState.success;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 8),

                  // Header icon + title
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Column(
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: OrenesColors.primaryGreen.withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.record_voice_over,
                            size: 36,
                            color: OrenesColors.primaryGreen,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          "Asistente Orenes",
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: OrenesColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "Genera claves de recaudación por voz",
                          style: TextStyle(
                            fontSize: 14,
                            color: OrenesColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Status Card
                  _buildStatusCard(provider, isIdle),

                  const SizedBox(height: 16),

                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: (provider.state == ConversationalState.speaking && 
                              provider.currentStep != CollectionStep.done)
                          ? ImageFiltered(
                              key: const ValueKey('blurred'),
                              imageFilter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0),
                              child: Opacity(
                                opacity: 0.6,
                                child: _buildDataCard(provider),
                              ),
                            )
                          : Container(
                              key: const ValueKey('clear'),
                              child: _buildDataCard(provider),
                            ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Action Button
                  _buildActionButton(context, provider, isIdle),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildStatusCard(ConversationalProvider provider, bool isIdle) {
    return Card(
      elevation: 2,
      shadowColor: _getColorForState(provider.state).withOpacity(0.3),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(
              "ESTADO DEL ASISTENTE",
              style: TextStyle(
                color: OrenesColors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (!isIdle) ...[
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(
                          _getColorForState(provider.state)),
                    ),
                  ),
                  const SizedBox(width: 14),
                ],
                Flexible(
                  child: Text(
                    _getTextForState(provider.state),
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: _getColorForState(provider.state),
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
            if (provider.lastRecognizedText.isNotEmpty) ...[
              const SizedBox(height: 16),
              Divider(color: Colors.grey.shade200),
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: OrenesColors.primaryGreen.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '"${provider.lastRecognizedText}"',
                  style: TextStyle(
                    fontStyle: FontStyle.italic,
                    fontSize: 15,
                    color: OrenesColors.textPrimary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDataCard(ConversationalProvider provider) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.assignment, size: 18, color: OrenesColors.primaryGreen),
                const SizedBox(width: 8),
                Text(
                  "Datos capturados",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: OrenesColors.textPrimary,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: _buildDataRows(provider.collectedData, provider.currentStep),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildDataRows(CollectedData data, CollectionStep activeStep) {
    final fields = [
      {'label': 'Salón', 'value': data.salon, 'icon': Icons.store, 'step': CollectionStep.salon},
      {'label': 'Motivo', 'value': data.motivo, 'icon': Icons.description, 'step': CollectionStep.motivo},
      {'label': 'Técnico', 'value': data.tecnico, 'icon': Icons.person, 'step': CollectionStep.tecnico},
      {'label': 'Tipo de Clave', 'value': data.tipoClave, 'icon': Icons.vpn_key, 'step': CollectionStep.tipoClave},
    ];

    return fields.map((field) {
      final hasValue = field['value'] != null;
      final isActive = field['step'] == activeStep;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: isActive ? OrenesColors.primaryGreen.withOpacity(0.06) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: isActive ? Border.all(color: OrenesColors.primaryGreen.withOpacity(0.3), width: 1.5) : null,
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: hasValue
                      ? OrenesColors.primaryGreen.withOpacity(0.1)
                      : isActive
                          ? OrenesColors.accent.withOpacity(0.15)
                          : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  field['icon'] as IconData,
                  size: 18,
                  color: hasValue
                      ? OrenesColors.primaryGreen
                      : isActive
                          ? OrenesColors.accent
                          : Colors.grey.shade400,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      field['label'] as String,
                      style: TextStyle(
                        fontSize: 12,
                        color: isActive ? OrenesColors.primaryGreen : OrenesColors.textSecondary,
                        fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasValue ? field['value'] as String : (isActive ? 'Esperando...' : '---'),
                      style: TextStyle(
                        fontSize: 15,
                        color: hasValue
                            ? OrenesColors.textPrimary
                            : isActive
                                ? OrenesColors.accent
                                : Colors.grey.shade400,
                        fontWeight: hasValue ? FontWeight.w600 : FontWeight.normal,
                        fontStyle: isActive && !hasValue ? FontStyle.italic : FontStyle.normal,
                      ),
                    ),
                  ],
                ),
              ),
              if (hasValue)
                Icon(Icons.check_circle, size: 20, color: OrenesColors.lightGreen)
              else if (isActive)
                Icon(Icons.mic, size: 20, color: OrenesColors.accent),
            ],
          ),
        ),
      );
    }).toList();
  }

  Widget _buildActionButton(BuildContext context, ConversationalProvider provider, bool isIdle) {
    if (isIdle) {
      return ElevatedButton.icon(
        onPressed: () => provider.startConversation(),
        icon: const Icon(Icons.mic, size: 26),
        label: const Padding(
          padding: EdgeInsets.symmetric(vertical: 18.0),
          child: Text(
            "INICIAR RECAUDACIÓN",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: OrenesColors.primaryGreen,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          elevation: 4,
          shadowColor: OrenesColors.primaryGreen.withOpacity(0.4),
        ),
      );
    } else if (provider.state == ConversationalState.confirmingAll || 
               provider.state == ConversationalState.correctingField) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ElevatedButton.icon(
            onPressed: () {
              provider.confirmAndGenerateJson();
            },
            icon: const Icon(Icons.check_circle, size: 26),
            label: const Padding(
              padding: EdgeInsets.symmetric(vertical: 18.0),
              child: Text(
                "CONFIRMAR Y GENERAR CLAVE",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: OrenesColors.primaryGreen,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              elevation: 4,
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: () => provider.stopConversation(),
            icon: const Icon(Icons.stop_circle_outlined, size: 26),
            label: const Padding(
              padding: EdgeInsets.symmetric(vertical: 18.0),
              child: Text(
                "CANCELAR PROCESO",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade600,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              elevation: 4,
            ),
          ),
        ],
      );
    } else {
      return ElevatedButton.icon(
        onPressed: () => provider.stopConversation(),
        icon: const Icon(Icons.stop_circle_outlined, size: 26),
        label: const Padding(
          padding: EdgeInsets.symmetric(vertical: 18.0),
          child: Text(
            "DETENER PROCESO",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.red.shade600,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          elevation: 4,
        ),
      );
    }
  }

  Color _getColorForState(ConversationalState state) {
    switch (state) {
      case ConversationalState.initial:
        return Colors.grey;
      case ConversationalState.speaking:
        return Colors.orange.shade700; // Destacar que la tablet habla
      case ConversationalState.listening:
        return Colors.blue.shade600; // Destacar que el usuario debe hablar
      case ConversationalState.confirmingAll:
        return OrenesColors.primaryGreen;
      case ConversationalState.correctingField:
        return OrenesColors.accent;
      case ConversationalState.executing:
        return OrenesColors.darkGreen;
      case ConversationalState.askingEmail:
        return OrenesColors.primaryGreen;
      case ConversationalState.emailing:
        return OrenesColors.darkGreen;
      case ConversationalState.success:
        return OrenesColors.lightGreen;
    }
  }

  String _getTextForState(ConversationalState state) {
    switch (state) {
      case ConversationalState.initial:
        return "Esperando instrucciones";
      case ConversationalState.speaking:
        return "Hablando...";
      case ConversationalState.listening:
        return "Te escucho...";
      case ConversationalState.confirmingAll:
        return "Confirma los datos";
      case ConversationalState.correctingField:
        return "¿Qué quieres cambiar?";
      case ConversationalState.executing:
        return "Generando clave...";
      case ConversationalState.askingEmail:
        return "Confirmando email...";
      case ConversationalState.emailing:
        return "Enviando email...";
      case ConversationalState.success:
        return "Proceso Completado ✓";
    }
  }

  void _showJsonModal(BuildContext context, ConversationalProvider provider) {
    final payload = {
      "salon": provider.collectedData.salon,
      "motivo": provider.collectedData.motivo,
      "tecnico": provider.collectedData.tecnico,
      "tipo_clave": provider.collectedData.tipoClave,
    };
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("JSON a Enviar al Backend"),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Container(
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade300),
          ),
          padding: const EdgeInsets.all(16),
          child: Text(
             const JsonEncoder.withIndent('  ').convert(payload),
             style: const TextStyle(fontFamily: 'monospace', fontSize: 13, color: Colors.black87),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("CERRAR"),
          ),
        ],
      ),
    );
  }
}
