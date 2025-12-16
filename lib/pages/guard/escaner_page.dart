import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../models/vehiculo.dart';

class EscanerPage extends StatefulWidget {
  const EscanerPage({super.key});

  @override
  State<EscanerPage> createState() => _EscanerPageState();
}

class _EscanerPageState extends State<EscanerPage> {
  final MobileScannerController _cameraController = MobileScannerController();

  @override
  void dispose() {
    _cameraController.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) async {
    if (capture.barcodes.isEmpty) return;
    final codigo = capture.barcodes.first.rawValue;
    if (codigo != null) {
      _cameraController.stop();
      await _procesarCodigo(codigo);
      _cameraController.start();
    }
  }

  // 🔥 QR = MATRÍCULA DEL ALUMNO → SOLO 1 VEHÍCULO (EL MÁS RECIENTE)
  Future<void> _procesarCodigo(String codigo) async {
    try {
      final supabase = Supabase.instance.client;

      final data = await supabase
          .from('vehiculos')
          .select('*, alumno_id:alumnos(*)')
          .eq('alumno_id.matricula', codigo)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (data == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Vehículo no encontrado"),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final vehiculo = Vehiculo.fromJson(data);

      final ultimo = await supabase
          .from('registros_acceso')
          .select()
          .eq('vehiculo_id', vehiculo.id)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      final String accion =
          (ultimo != null && ultimo['tipo_movimiento'] == 'ENTRADA')
          ? 'SALIDA'
          : 'ENTRADA';

      if (!mounted) return;
      _mostrarFicha(vehiculo, accion);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
      );
    }
  }

  void _mostrarFicha(Vehiculo v, String accion) {
    final esEntrada = accion == 'ENTRADA';
    final colorEstado = esEntrada
        ? Colors.green.shade700
        : Colors.orange.shade800;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
        ),
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 50,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 20),
            CircleAvatar(
              radius: 40,
              backgroundColor: colorEstado.withOpacity(0.1),
              child: Icon(
                esEntrada ? Icons.login : Icons.logout,
                size: 40,
                color: colorEstado,
              ),
            ),
            const SizedBox(height: 15),
            Text(
              "REGISTRAR $accion",
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: colorEstado,
              ),
            ),
            const Divider(height: 40),
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: Colors.grey[200]!),
              ),
              child: Column(
                children: [
                  _FilaDato(Icons.badge, "Matrícula", v.matriculaAlumno),
                  const Divider(),
                  _FilaDato(
                    Icons.directions_car_filled,
                    "Vehículo",
                    "${v.marca} ${v.modelo}",
                  ),
                  const Divider(),
                  _FilaDato(
                    Icons.pin_drop,
                    "Placas",
                    v.placas,
                    esDatoPrincipal: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),
            SizedBox(
              width: double.infinity,
              height: 60,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: colorEstado,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                onPressed: () async {
                  await Supabase.instance.client
                      .from('registros_acceso')
                      .insert({'vehiculo_id': v.id, 'tipo_movimiento': accion});

                  Navigator.pop(context);

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text("$accion exitosa"),
                      backgroundColor: colorEstado,
                    ),
                  );
                },
                child: Text(
                  "CONFIRMAR $accion",
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text("Escáner de Seguridad"),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      floatingActionButton: FloatingActionButton.extended(
        label: const Text("TEST"),
        icon: const Icon(Icons.bug_report),
        backgroundColor: Colors.red,
        onPressed: () => _procesarCodigo("MAX001"), // usa una matrícula real
      ),
      body: Stack(
        children: [
          MobileScanner(controller: _cameraController, onDetect: _onDetect),
          _OverlayScanner(),
        ],
      ),
    );
  }
}

class _OverlayScanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ColorFiltered(
          colorFilter: ColorFilter.mode(
            Colors.black.withOpacity(0.7),
            BlendMode.srcOut,
          ),
          child: Stack(
            children: [
              Container(color: Colors.black),
              Center(
                child: Container(
                  width: 280,
                  height: 280,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
            ],
          ),
        ),
        Center(
          child: Container(
            width: 280,
            height: 280,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.white, width: 3),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.qr_code_scanner, color: Colors.white54, size: 50),
                SizedBox(height: 10),
                Text("Escaneando...", style: TextStyle(color: Colors.white70)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _FilaDato extends StatelessWidget {
  final IconData icon;
  final String titulo;
  final String valor;
  final bool esDatoPrincipal;

  const _FilaDato(
    this.icon,
    this.titulo,
    this.valor, {
    this.esDatoPrincipal = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: Colors.grey),
        const SizedBox(width: 15),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              Text(
                valor,
                style: TextStyle(
                  fontSize: esDatoPrincipal ? 20 : 16,
                  fontWeight: esDatoPrincipal
                      ? FontWeight.bold
                      : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
