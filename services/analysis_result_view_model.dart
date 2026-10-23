import 'package:prototype/services/yolo_detector.dart';

class AnalysisResultViewModel {
  const AnalysisResultViewModel._();

  static const Set<String> _diseaseLabels = {
    'corn_brown_spot',
    'corn_common_rust',
    'corn_downey_mildew',
    'corn_gray_leaf_spot',
    'northern_corn_leaf_blight',
    'corn_leaf_blight',
  };

  static String formatDiseaseName(String rawLabel) {
    final normalized = rawLabel
        .toLowerCase()
        .replaceAll('-', ' ')
        .replaceAll('_', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (normalized == 'corn leaf blight' ||
        normalized == 'northern corn leaf blight') {
      return 'Northern Corn Leaf Blight';
    }
    return rawLabel;
  }

  static String resolveDisplayName(ImageAnalysisResult result) {
    final topLabelDisplay = _displayNameFromCandidate(result.topLabel);
    if (topLabelDisplay != null) return topLabelDisplay;

    final statusDisplay = _displayNameFromCandidate(result.status);
    if (statusDisplay != null) {
      return statusDisplay;
    }
    return result.status.isNotEmpty ? result.status : 'Unknown Result';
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

    final displayName = YoloDetector.singleModelLabelToDisplayName(value) ??
        YoloDetector.diseaseLabelToDisplayName(value) ??
        (normalized.contains('rust')
            ? 'Corn Common Rust'
            : normalized.contains('gray')
                ? 'Corn Gray Leaf Spot'
                : null);
    return displayName == null ? null : formatDiseaseName(displayName);
  }

  static bool isAccepted(ImageAnalysisResult result) {
    return result.isCornLeaf &&
        !isInconclusive(result) &&
        result.status != 'Not Corn Leaf';
  }

  static bool isInconclusive(ImageAnalysisResult result) {
    final status = result.status.toLowerCase();
    final label = result.topLabel.toLowerCase().trim();
    if (label.isNotEmpty &&
        label != 'low_confidence' &&
        label != 'inconclusive') {
      return false;
    }
    return status.contains('uncertain') ||
        status.contains('inconclusive') ||
        status.contains('unclear') ||
        label == 'low_confidence' ||
        label == 'inconclusive';
  }

  static bool isConfirmedDisease(ImageAnalysisResult result) {
    final label = result.topLabel.toLowerCase().replaceAll('-', '_');
    return result.isCornLeaf && _diseaseLabels.contains(label);
  }
}
