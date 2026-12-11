import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../config/constants.dart';

/// Sposta e ingrandisci la foto dentro il riquadro.
/// Restituisce con Navigator.pop il File quadrato ritagliato.
class FotoRitaglioScreen extends StatefulWidget {
  final File foto;
  const FotoRitaglioScreen({super.key, required this.foto});

  @override
  State<FotoRitaglioScreen> createState() => _FotoRitaglioScreenState();
}

class _FotoRitaglioScreenState extends State<FotoRitaglioScreen> {
  final _area = GlobalKey();
  final _controllo = TransformationController();
  Size? _dimensioni;
  double? _latoImpostato;
  bool _salvando = false;
  bool _errore = false;

  @override
  void initState() {
    super.initState();
    _leggiDimensioni();
  }

  Future<void> _leggiDimensioni() async {
    try {
      final img = await decodeImageFromList(await widget.foto.readAsBytes());
      final s = Size(img.width.toDouble(), img.height.toDouble());
      img.dispose();
      if (mounted) setState(() => _dimensioni = s);
    } catch (_) {
      if (mounted) setState(() => _errore = true);
    }
  }

  @override
  void dispose() {
    _controllo.dispose();
    super.dispose();
  }

  Future<void> _conferma() async {
    if (_salvando || _latoImpostato == null) return;
    setState(() => _salvando = true);
    try {
      final boundary = _area.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await boundary.toImage(pixelRatio: 800 / _latoImpostato!);
      final dati = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      final file = File('${Directory.systemTemp.path}/cv_foto_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(dati!.buffer.asUint8List(), flush: true);
      if (mounted) Navigator.pop(context, file);
    } catch (_) {
      if (!mounted) return;
      setState(() => _salvando = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Non riesco a ritagliare la foto. Riprova.'), backgroundColor: Colors.red),
      );
    }
  }

  Widget _riquadro(double lato) {
    final d = _dimensioni!;
    // La foto parte grande quanto basta a riempire il riquadro, centrata.
    final scala = math.max(lato / d.width, lato / d.height);
    final w = d.width * scala, h = d.height * scala;
    if (_latoImpostato != lato) {
      _latoImpostato = lato;
      _controllo.value = Matrix4.translationValues((lato - w) / 2, (lato - h) / 2, 0);
    }
    return SizedBox(
      width: lato,
      height: lato,
      child: Stack(children: [
        RepaintBoundary(
          key: _area,
          child: ClipRect(
            child: InteractiveViewer(
              transformationController: _controllo,
              constrained: false,
              minScale: 1,
              maxScale: 8,
              child: Image.file(widget.foto, width: w, height: h, fit: BoxFit.fill),
            ),
          ),
        ),
        const Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _CornicePainter()))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Sistema la foto', style: TextStyle(color: Colors.white, fontSize: 17)),
      ),
      body: SafeArea(
        child: Column(children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Text(
              'Muovi la foto con un dito.\nIngrandiscila con due dita.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
          ),
          Expanded(
            child: Center(
              child: _errore
                  ? const Text('Foto non leggibile', style: TextStyle(color: Colors.white))
                  : _dimensioni == null
                      ? const CircularProgressIndicator(color: Colors.white)
                      : LayoutBuilder(
                          builder: (_, c) => _riquadro(math.min(c.maxWidth, c.maxHeight) - 24),
                        ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _dimensioni == null || _salvando ? null : _conferma,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(_salvando ? 'Attendi...' : 'Fatto', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Scurisce gli angoli e disegna il cerchio guida.
class _CornicePainter extends CustomPainter {
  const _CornicePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final cerchio = Offset.zero & size;
    canvas.drawPath(
      Path.combine(PathOperation.difference, Path()..addRect(cerchio), Path()..addOval(cerchio)),
      Paint()..color = Colors.black.withValues(alpha: 0.55),
    );
    canvas.drawOval(
      cerchio.deflate(1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
