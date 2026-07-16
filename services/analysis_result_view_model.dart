import 'package:prototype/services/yolo_detector.dart';

class AnalysisResultViewModel {
  const AnalysisResultViewModel._();

  static String resolveDisplayName(ImageAnalysisResult result) {
    final statusDisplay = _displayNameFromCandidate(result.status);
    final topLabelDisplay = _displayNameFromCandidate(result.topLabel);

    if (result.isCornLeaf) {
      if (statusDisplay != null) {
        return statusDisplay;
      }
      if (topLabelDisplay != null) {
        return topLabelDisplay;
      }
      return 'Healthy Corn Leaf';
    }

    if (statusDisplay != null) {
      return statusDisplay;
    }
    if (result.status != 'Not Corn Leaf') {
      return result.status;
    }
    return 'Not Corn Leaf';
  }

  static String? _displayNameFromCandidate(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }

    final normalized = value.toLowerCase();
    if (normalized.contains('not corn') ||
        normalized.contains('non corn') ||
        normalized.contains('not_corn') ||
        normalized.contains('non_corn')) {
      return 'Not Corn Leaf';
    }

    return YoloDetector.singleModelLabelToDisplayName(value) ??
        YoloDetector.diseaseLabelToDisplayName(value) ??
        (normalized.contains('rust')
            ? 'Corn Common Rust'
            : normalized.contains('gray')
                ? 'Corn Gray Leaf Spot'
                : null);
  }

  static bool isAccepted(ImageAnalysisResult result) {
    return result.isCornLeaf && result.status != 'Not Corn Leaf';
  }
}
