import 'dart:async';
import 'dart:isolate';
import 'dart:io';
import 'dart:developer' as developer;

import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

class _IsolateMessage {
  final SendPort replyTo;
  final dynamic payload;
  _IsolateMessage(this.replyTo, this.payload);
}

/// A simple long-lived isolate that loads TFLite interpreters and runs
/// inference on request. Use `InferenceIsolate.instance` to interact.
class InferenceIsolate {
  InferenceIsolate._();
  static final InferenceIsolate instance = InferenceIsolate._();

  Isolate? _isolate;
  SendPort? _sendPort;
  Completer<void>? _ready;

  Future<void> ensureStarted(
      {required String cornModelAsset,
      required String diseaseModelAsset}) async {
    if (_ready != null) return _ready!.future;
    _ready = Completer<void>();

    final cornBytes = await _loadModelBytes(cornModelAsset);
    final diseaseBytes = await _loadModelBytes(diseaseModelAsset);

    final receive = ReceivePort();
    _isolate = await Isolate.spawn<_IsolateMessage>(
        _isolateEntry,
        _IsolateMessage(
            receive.sendPort, {'corn': cornBytes, 'disease': diseaseBytes}),
        debugName: 'inference_isolate');

    receive.listen((message) {
      if (message is SendPort) {
        _sendPort = message;
        _ready?.complete();
      }
    });

    return _ready!.future;
  }

  Future<List<List<double>>?> runModel(
      String modelKey, List<dynamic> inputs) async {
    if (_sendPort == null) {
      throw StateError('Inference isolate not started');
    }
    final rp = ReceivePort();
    _sendPort!.send({
      'cmd': 'run',
      'model': modelKey,
      'inputs': inputs,
      'reply': rp.sendPort
    });
    // Wait for a reply but avoid hanging forever
    final result =
        await rp.first.timeout(const Duration(seconds: 15), onTimeout: () {
      rp.close();
      return null;
    });
    rp.close();
    if (result is List) {
      return List<List<double>>.from(result.map((r) => List<double>.from(r)));
    }
    return null;
  }

  Future<void> stop() async {
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _sendPort = null;
    _ready = null;
  }

  Future<Uint8List> _loadModelBytes(String assetPath) async {
    final byteData = await rootBundle.load(assetPath);
    return byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
  }

  static Future<void> _isolateEntry(_IsolateMessage msg) async {
    final mainSend = msg.replyTo;
    final payload = msg.payload as Map;
    final cornModel = payload['corn'] as Uint8List;
    final diseaseModel = payload['disease'] as Uint8List;

    final rp = ReceivePort();
    mainSend.send(rp.sendPort);

    Interpreter? cornInterpreter;
    Interpreter? diseaseInterpreter;

    rp.listen((dynamic message) async {
      try {
        if (message is Map && message['cmd'] == 'init') {
          // Not used currently.
        } else if (message is Map && message['cmd'] == 'run') {
          final model = message['model'] as String;
          final inputs = message['inputs'] as List<dynamic>;
          final SendPort reply = message['reply'] as SendPort;

          // Lazy-load interpreters.
          if (cornInterpreter == null) {
            try {
              final options = InterpreterOptions()
                ..threads = Platform.isAndroid ? 2 : 1;
              cornInterpreter =
                  Interpreter.fromBuffer(cornModel, options: options);
              print('Interpreter created successfully');
              print('[InferenceIsolate] Loaded corn model bytes');
            } catch (e, st) {
              print('Interpreter creation failed');
              print(
                  '[InferenceIsolate] Failed to load corn model $cornModel: $e');
              developer.log('cornModelLoad', error: e, stackTrace: st);
              cornInterpreter = null;
            }
          }
          if (diseaseInterpreter == null) {
            try {
              final options = InterpreterOptions()
                ..threads = Platform.isAndroid ? 2 : 1;
              diseaseInterpreter =
                  Interpreter.fromBuffer(diseaseModel, options: options);
              print('Interpreter created successfully');
              print('[InferenceIsolate] Loaded disease model bytes');
            } catch (e, st) {
              print('Interpreter creation failed');
              print(
                  '[InferenceIsolate] Failed to load disease model $diseaseModel: $e');
              developer.log('diseaseModelLoad', error: e, stackTrace: st);
              diseaseInterpreter = null;
            }
          }

          Interpreter? interpreter =
              model == 'disease' ? diseaseInterpreter : cornInterpreter;
          if (interpreter == null) {
            // Respond with empty outputs list to indicate failure to run
            reply.send(null);
            return;
          }

          final outputs = <List<double>>[];
          for (final input in inputs) {
            try {
              final inputTensor = interpreter.getInputTensor(0);
              final outputTensor = interpreter.getOutputTensor(0);
              print('Input tensor shape: ${inputTensor.shape}');
              print('Output tensor shape: ${outputTensor.shape}');
              final outSize =
                  outputTensor.shape.isNotEmpty ? outputTensor.shape.last : 1;
              final output = List.generate(
                  1, (_) => List<double>.filled(outSize, 0.0, growable: false),
                  growable: false);
              interpreter.run([input], output);
              final rawOutput = output.isNotEmpty && output[0].isNotEmpty
                  ? output[0]
                  : <double>[];
              print('Raw output: $rawOutput');
              final scores = output.isNotEmpty && output[0].isNotEmpty
                  ? output[0].map((v) => v.toDouble()).toList(growable: false)
                  : <double>[];
              outputs.add(scores);
            } catch (e, st) {
              print('[InferenceIsolate] Inference error: $e');
              developer.log('inferenceError', error: e, stackTrace: st);
              outputs.add(<double>[]);
            }
          }

          reply.send(outputs);
        }
      } catch (_) {
        // ignore
      }
    });
  }
}
