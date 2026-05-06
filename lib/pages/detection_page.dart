import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:yaml/yaml.dart';

// ─── TIDAK ADA PERUBAHAN PADA LOGIC AI ─────────────────────────────────────

class DetectionPage extends StatefulWidget {
  const DetectionPage({super.key});

  @override
  State<DetectionPage> createState() => _DetectionPageState();
}

class _DetectionPageState extends State<DetectionPage> {
  Interpreter? _interpreter;
  File? _image;
  List<Detection> detections = [];
  List<String> labels = [];
  bool _isProcessing = false;
  bool _isReady = false;

  final int inputSize = 640;
  final double confThreshold = 0.1;
  final double iouThreshold = 0.35;

  int originalWidth = 0;
  int originalHeight = 0;

  @override
  void initState() {
    super.initState();
    initAll();
  }

  Future<void> initAll() async {
    await Future.wait([
      loadLabelsFromYaml(),
      loadModel(),
    ]);
    setState(() {
      _isReady = _interpreter != null && labels.isNotEmpty;
    });
  }

  Future<void> loadModel() async {
    try {
      _interpreter = await Interpreter.fromAsset('assets/best.tflite');
      print("Model Loaded ✅");
      print("Input: ${_interpreter!.getInputTensors()[0].shape}");
      print("Output: ${_interpreter!.getOutputTensors()[0].shape}");
    } catch (e) {
      print("Error loading model: $e");
    }
  }

  Future<void> loadLabelsFromYaml() async {
    try {
      final yamlString = await rootBundle.loadString('assets/data.yaml');
      final yamlMap = loadYaml(yamlString);
      final names = yamlMap['names'];
      if (names is YamlList) {
        labels = names.map((e) => e.toString()).toList();
      } else if (names is YamlMap) {
        final sortedKeys = names.keys.toList()..sort();
        labels = sortedKeys.map((k) => names[k].toString()).toList();
      }
      print("Labels loaded: ${labels.length} -> $labels");
    } catch (e) {
      print("Error loading labels: $e");
    }
  }

  Future<void> pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final XFile? picked = await picker.pickImage(source: source);
    if (picked != null) {
      setState(() {
        _image = File(picked.path);
        detections = [];
      });

      img.Image decoded = img.decodeImage(_image!.readAsBytesSync())!;
      originalWidth = decoded.width;
      originalHeight = decoded.height;

      await runModel(_image!);
    }
  }

  List<List<List<List<double>>>> preprocessFloat(File imageFile) {
    img.Image image = img.decodeImage(imageFile.readAsBytesSync())!;
    img.Image rgbImage = image.convert(numChannels: 3);
    img.Image resized = img.copyResize(
      rgbImage,
      width: inputSize,
      height: inputSize,
    );

    return List.generate(
      1,
      (_) => List.generate(
        inputSize,
        (y) => List.generate(inputSize, (x) {
          final pixel = resized.getPixel(x, y);
          return [pixel.r / 255.0, pixel.g / 255.0, pixel.b / 255.0];
        }),
      ),
    );
  }

  Future<void> runModel(File imageFile) async {
    if (_interpreter == null || labels.isEmpty) {
      print('runModel skipped: interpreter=${_interpreter != null}, labels=${labels.length}');
      return;
    }
    setState(() => _isProcessing = true);

    try {
      final inputTensor = preprocessFloat(imageFile);
      final numClasses = labels.length;
      final numChannels = 4 + numClasses;
      final numAnchors = 8400;

      var rawOutput = List.generate(
        1,
        (_) => List.generate(numChannels, (_) => List.filled(numAnchors, 0.0)),
      );

      _interpreter!.run(inputTensor, rawOutput);

      List<double> allConfs = [];
      for (int anchor = 0; anchor < numAnchors; anchor++) {
        double maxConf = 0.0;
        for (int c = 0; c < numClasses; c++) {
          double conf = rawOutput[0][4 + c][anchor].toDouble();
          if (conf > maxConf) maxConf = conf;
        }
        allConfs.add(maxConf);
      }
      allConfs.sort((a, b) => b.compareTo(a));
      print("Top 5 confidences: ${allConfs.sublist(0, 5)}");
      print("Conf > $confThreshold: ${allConfs.where((c) => c > confThreshold).length}");

      List<Detection> rawDetections = [];

      for (int anchor = 0; anchor < numAnchors; anchor++) {
        double cx = rawOutput[0][0][anchor].toDouble() * originalWidth;
        double cy = rawOutput[0][1][anchor].toDouble() * originalHeight;
        double w = rawOutput[0][2][anchor].toDouble() * originalWidth;
        double h = rawOutput[0][3][anchor].toDouble() * originalHeight;

        double maxConf = 0.0;
        int bestClass = 0;

        for (int c = 0; c < numClasses; c++) {
          double conf = rawOutput[0][4 + c][anchor].toDouble();
          if (conf > maxConf) {
            maxConf = conf;
            bestClass = c;
          }
        }

        if (maxConf >= confThreshold) {
          rawDetections.add(
            Detection(
              cx: cx,
              cy: cy,
              w: w,
              h: h,
              confidence: maxConf,
              classIndex: bestClass,
            ),
          );
        }
      }

      print("Raw detections: ${rawDetections.length}");
      List<Detection> nmsResult = applyNMS(rawDetections);
      print("After NMS: ${nmsResult.length}");

      setState(() {
        detections = nmsResult;
        _isProcessing = false;
      });
    } catch (e) {
      print("ERROR: $e");
      setState(() => _isProcessing = false);
    }
  }

  List<Detection> applyNMS(List<Detection> dets) {
    dets.sort((a, b) => b.confidence.compareTo(a.confidence));
    List<Detection> result = [];
    List<bool> suppressed = List.filled(dets.length, false);

    for (int i = 0; i < dets.length; i++) {
      if (suppressed[i]) continue;
      result.add(dets[i]);
      for (int j = i + 1; j < dets.length; j++) {
        if (suppressed[j]) continue;
        if (dets[i].classIndex == dets[j].classIndex &&
            iou(dets[i], dets[j]) > iouThreshold) {
          suppressed[j] = true;
        }
      }
    }
    return result;
  }

  double iou(Detection a, Detection b) {
    double x1 = max(a.left, b.left);
    double y1 = max(a.top, b.top);
    double x2 = min(a.right, b.right);
    double y2 = min(a.bottom, b.bottom);
    double interArea = max(0, x2 - x1) * max(0, y2 - y1);
    double unionArea = a.area + b.area - interArea;
    return unionArea == 0 ? 0 : interArea / unionArea;
  }

  // Warna per kelas — mendukung hingga 6 label berbeda
  // Urutan warna disesuaikan dengan urutan label di data.yaml
  Color _colorForClass(int classIndex) {
    const colors = [
      Color(0xff43e97b), // label 0 → hijau terang
      Color(0xffff6b6b), // label 1 → merah
      Color(0xff4facfe), // label 2 → biru
      Color(0xffffd700), // label 3 → kuning
      Color(0xffff9f43), // label 4 → oranye
      Color(0xffcd84f1), // label 5 → ungu
    ];
    // Modulo agar tidak error walau jumlah kelas melebihi 6
    return colors[classIndex % colors.length];
  }

  // ─── UI ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,

      // AppBar transparan agar menyatu dengan background gradient
      appBar: AppBar(
        title: const Text(
          "Deteksi Penyakit Tomat",
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),

      body: Container(
        // Background gradient sama seperti HomePage
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xff0f0c29), Color(0xff302b63), Color(0xff24243e)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 12),

              // ── STATUS MODEL ──────────────────────────────────────────────
              // Menampilkan status: "Model siap" atau "Memuat model..."
              _buildStatusBadge(),

              const SizedBox(height: 16),

              // ── TOMBOL KAMERA & GALERI ────────────────────────────────────
              _buildActionButtons(),

              const SizedBox(height: 16),

              // ── INFO HASIL DETEKSI ─────────────────────────────────────────
              // Muncul hanya jika ada deteksi
              if (detections.isNotEmpty) _buildResultInfo(),

              // ── LEGENDA LABEL ──────────────────────────────────────────────
              // Tampil hanya jika label sudah dimuat
              if (labels.isNotEmpty && !_isProcessing) _buildLabelLegend(),

              const SizedBox(height: 8),

              // ── AREA GAMBAR ────────────────────────────────────────────────
              // Menggunakan Expanded agar tidak overflow
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _buildImageArea(),
                ),
              ),

              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  // ── Widget status model (siap / memuat / memproses) ──────────────────────
  Widget _buildStatusBadge() {
    String statusText;
    Color statusColor;
    IconData statusIcon;

    if (_isProcessing) {
      statusText = "Sedang menganalisis...";
      statusColor = const Color(0xffffd700); // kuning
      statusIcon = Icons.hourglass_top_rounded;
    } else if (_isReady) {
      statusText = "Model siap";
      statusColor = const Color(0xff43e97b); // hijau
      statusIcon = Icons.check_circle_rounded;
    } else {
      statusText = "Memuat model dan label...";
      statusColor = Colors.white54;
      statusIcon = Icons.sync_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: statusColor.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: statusColor.withOpacity(0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Tampilkan loading spinner saat memproses, icon lainnya saat tidak
          _isProcessing
              ? SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: statusColor,
                  ),
                )
              : Icon(statusIcon, size: 14, color: statusColor),
          const SizedBox(width: 8),
          Text(
            statusText,
            style: TextStyle(
              color: statusColor,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ── Tombol Kamera dan Galeri ─────────────────────────────────────────────
  Widget _buildActionButtons() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          // Tombol Kamera
          Expanded(
            child: GestureDetector(
              onTap: _isProcessing || !_isReady
                  ? null
                  : () => pickImage(ImageSource.camera),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: LinearGradient(
                    colors: _isProcessing || !_isReady
                        ? [Colors.grey.shade700, Colors.grey.shade600]
                        : [const Color(0xff43e97b), const Color(0xff38f9d7)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: _isProcessing || !_isReady
                      ? []
                      : [
                          BoxShadow(
                            color: const Color(0xff43e97b).withOpacity(0.4),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.camera_alt_rounded, color: Colors.white, size: 22),
                    SizedBox(width: 8),
                    Text(
                      "Kamera",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(width: 12),

          // Tombol Galeri
          Expanded(
            child: GestureDetector(
              onTap: _isProcessing || !_isReady
                  ? null
                  : () => pickImage(ImageSource.gallery),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: LinearGradient(
                    colors: _isProcessing || !_isReady
                        ? [Colors.grey.shade700, Colors.grey.shade600]
                        : [const Color(0xff4facfe), const Color(0xff00f2fe)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: _isProcessing || !_isReady
                      ? []
                      : [
                          BoxShadow(
                            color: const Color(0xff4facfe).withOpacity(0.4),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.photo_rounded, color: Colors.white, size: 22),
                    SizedBox(width: 8),
                    Text(
                      "Galeri",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Info hasil deteksi: jumlah objek ditemukan ───────────────────────────
  Widget _buildResultInfo() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.15)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.layers_rounded, color: Colors.white70, size: 16),
          const SizedBox(width: 8),
          Text(
            "Ditemukan: ${detections.length} objek",
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ── Legenda label: titik warna + nama kelas ─────────────────────────────
  Widget _buildLabelLegend() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.12)),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 6,
        children: List.generate(labels.length, (i) {
          final color = _colorForClass(i);
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Titik warna kecil sebagai penanda
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                labels[i],
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  // ── Area gambar utama: kosong / gambar + bounding box ────────────────────
  Widget _buildImageArea() {
    // Saat belum ada gambar, tampilkan placeholder
    if (_image == null) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: Colors.white.withOpacity(0.15),
            width: 1.5,
          ),
        ),
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_photo_alternate_rounded,
                  size: 64, color: Colors.white30),
              SizedBox(height: 16),
              Text(
                "Belum ada gambar",
                style: TextStyle(
                  color: Colors.white38,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
              SizedBox(height: 6),
              Text(
                "Ambil gambar menggunakan\nkamera atau pilih dari galeri",
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white24, fontSize: 12),
              ),
            ],
          ),
        ),
      );
    }

    // Saat ada gambar: gambar + bounding box overlay
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        // Shadow ringan di sekitar area gambar
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.4),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: LayoutBuilder(
          builder: (context, constraints) {
            double widgetWidth = constraints.maxWidth;
            double widgetHeight = constraints.maxHeight;
            double imageAspect = originalWidth / originalHeight;
            double widgetAspect = widgetWidth / widgetHeight;

            // Hitung posisi gambar agar bounding box sesuai
            double displayWidth, displayHeight;
            double offsetX = 0, offsetY = 0;

            if (imageAspect > widgetAspect) {
              displayWidth = widgetWidth;
              displayHeight = widgetWidth / imageAspect;
              offsetY = (widgetHeight - displayHeight) / 2;
            } else {
              displayHeight = widgetHeight;
              displayWidth = widgetHeight * imageAspect;
              offsetX = (widgetWidth - displayWidth) / 2;
            }

            double scaleX = displayWidth / originalWidth;
            double scaleY = displayHeight / originalHeight;

            return Stack(
              children: [
                // Gambar utama
                Center(
                  child: Image.file(_image!, fit: BoxFit.contain),
                ),

                // Bounding box overlay — LOGIC TIDAK DIUBAH
                ...detections.map((d) {
                  final color = _colorForClass(d.classIndex);
                  return Positioned(
                    left: d.left * scaleX + offsetX,
                    top: d.top * scaleY + offsetY,
                    width: d.w * scaleX,
                    height: d.h * scaleY,
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: color, width: 2.5),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: Container(
                          // Label semi-transparan agar lebih mudah dibaca
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.85),
                            borderRadius: const BorderRadius.only(
                              bottomRight: Radius.circular(6),
                            ),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          child: Text(
                            "${d.classIndex < labels.length ? labels[d.classIndex] : 'cls${d.classIndex}'} ${(d.confidence * 100).toStringAsFixed(1)}%",
                            style: const TextStyle(
                              color: Colors.black,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ],
            );
          },
        ),
      ),
    );
  }
}

// ─── MODEL DETECTION (tidak diubah sama sekali) ──────────────────────────────

class Detection {
  final double cx, cy, w, h, confidence;
  final int classIndex;

  Detection({
    required this.cx,
    required this.cy,
    required this.w,
    required this.h,
    required this.confidence,
    required this.classIndex,
  });

  double get left => cx - w / 2;
  double get top => cy - h / 2;
  double get right => cx + w / 2;
  double get bottom => cy + h / 2;
  double get area => w * h;
}
