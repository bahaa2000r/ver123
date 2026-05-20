import 'package:flutter/material.dart';
import 'package:flutter_zxing/flutter_zxing.dart';

import '../core/app_colors.dart';

class BarcodeScannerScreen extends StatefulWidget {
  const BarcodeScannerScreen({super.key});

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen> {
  final TextEditingController manualController = TextEditingController();
  bool scanned = false;
  bool showHelp = true;
  String? lastError;

  @override
  void dispose() {
    manualController.dispose();
    super.dispose();
  }

  void _finish(String code) {
    final clean = code.trim();
    if (clean.isEmpty || clean == '-1' || scanned) return;
    scanned = true;
    if (mounted) Navigator.pop(context, clean);
  }

  void _onScan(Code? code) {
    final value = code?.text?.trim();
    if (code?.isValid == true && value != null && value.isNotEmpty) {
      _finish(value);
    }
  }

  void _onScanFailure(Code? code) {
    final error = code?.error?.trim();
    if (error != null && error.isNotEmpty && mounted) {
      setState(() => lastError = 'تعذر قراءة الرمز الآن، ثبّت الخطوط داخل الإطار أو استخدم الإدخال اليدوي.');
    }
  }

  void _onControllerCreated(CameraController? controller, Exception? error) {
    if (error != null && mounted) {
      setState(() => lastError = 'تعذر تشغيل الكاميرا. تأكد من صلاحية الكاميرا ثم أعد المحاولة.');
    }
  }

  Future<void> _openManualInput() async {
    manualController.clear();
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: AppColors.bgSurface,
          title: const Text('إدخال الباركود يدويًا'),
          content: TextField(
            controller: manualController,
            autofocus: true,
            keyboardType: TextInputType.text,
            textAlign: TextAlign.right,
            decoration: const InputDecoration(
              labelText: 'اكتب رقم الباركود أو الرمز',
              prefixIcon: Icon(Icons.qr_code_2),
            ),
            onSubmitted: (text) => Navigator.pop(dialogContext, text.trim()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, manualController.text.trim()),
              child: const Text('اعتماد'),
            ),
          ],
        ),
      ),
    );

    if (value != null && value.trim().isNotEmpty) {
      _finish(value);
    }
  }

  void _resetScanner() {
    setState(() {
      scanned = false;
      lastError = null;
      showHelp = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.bgApp,
        appBar: AppBar(
          backgroundColor: AppColors.bgSurface,
          title: const Text('قراءة الباركود والخطوط'),
          actions: [
            IconButton(
              tooltip: 'إعادة تشغيل القراءة',
              onPressed: _resetScanner,
              icon: const Icon(Icons.refresh),
            ),
            IconButton(
              tooltip: 'إدخال يدوي',
              onPressed: _openManualInput,
              icon: const Icon(Icons.keyboard),
            ),
          ],
        ),
        body: SafeArea(
          child: Stack(
            children: [
              ReaderWidget(
                onScan: _onScan,
                onScanFailure: _onScanFailure,
                onControllerCreated: _onControllerCreated,
                cropPercent: 0.72,
                tryInverted: true,
                tryDownscale: true,
                scanDelay: const Duration(milliseconds: 350),
                resolution: ResolutionPreset.high,
                lensDirection: CameraLensDirection.back,
                flashOnIcon: const Icon(Icons.flash_on),
                flashOffIcon: const Icon(Icons.flash_off),
                flashAlwaysIcon: const Icon(Icons.flash_on),
                flashAutoIcon: const Icon(Icons.flash_auto),
                toggleCameraIcon: const Icon(Icons.switch_camera),
                galleryIcon: const Icon(Icons.photo_library),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (lastError != null)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.70),
                            border: Border.all(color: Colors.redAccent),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            lastError!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                        ),
                      if (showHelp)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.70),
                            border: Border.all(color: AppColors.accent),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Text(
                            'يدعم قراءة الباركود الخطي مثل EAN / UPC / Code128 وكذلك QR. ضع الخطوط داخل الإطار وثبّت الهاتف لحظة.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, height: 1.5),
                          ),
                        ),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _openManualInput,
                          icon: const Icon(Icons.keyboard),
                          label: const Text('إدخال الباركود يدويًا'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
