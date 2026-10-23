enum DiseaseLanguage { english, tagalog }

class DiseaseDescriptionContent {
  const DiseaseDescriptionContent({
    required this.symptoms,
    required this.conditions,
    required this.management,
  });

  final List<String> symptoms;
  final List<String> conditions;
  final List<String> management;
}

class DiseaseData {
  const DiseaseData({
    required this.name,
    required this.en,
    required this.tl,
  });

  final String name;
  final DiseaseDescriptionContent en;
  final DiseaseDescriptionContent tl;

  DiseaseDescriptionContent contentFor(DiseaseLanguage language) {
    return switch (language) {
      DiseaseLanguage.english => en,
      DiseaseLanguage.tagalog => tl,
    };
  }

  static const Map<String, DiseaseData> diseases = {
    'Gray Leaf Spot': DiseaseData(
      name: 'Gray Leaf Spot',
      en: DiseaseDescriptionContent(
        symptoms: [
          'Small spots appear on the leaves and grow into long, rectangular gray or brown lesions.',
          'The spots usually follow the direction of the leaf veins.',
          'Severe infection can cause leaves to dry.',
        ],
        conditions: [
          'Develops well in warm and humid weather.',
          'Frequent rain and wet leaves can increase the disease.',
        ],
        management: [
          'Use resistant corn varieties when available.',
          'Rotate corn with other crops.',
          'Remove or bury infected plant remains after harvest.',
          'Use recommended fungicides when needed.',
        ],
      ),
      tl: DiseaseDescriptionContent(
        symptoms: [
          'Lumilitaw ang maliliit na batik sa dahon at nagiging mahaba at parihabang kulay abo o kayumangging sugat.',
          'Karaniwang sumusunod ang mga batik sa direksyon ng ugat ng dahon.',
          'Kapag malala, maaaring matuyo ang mga dahon.',
        ],
        conditions: [
          'Mas mabilis kumalat sa mainit at mahalumigmig na panahon.',
          'Ang madalas na pag-ulan at basang dahon ay nakakatulong sa pagkalat nito.',
        ],
        management: [
          'Gumamit ng uri ng mais na matibay sa sakit kung mayroon.',
          'Magpalit-palit ng tanim at huwag laging mais ang itanim.',
          'Alisin o ibaon ang mga may sakit na dahon at halaman pagkatapos ng ani.',
          'Gumamit ng inirerekomendang fungicide kung kinakailangan.',
        ],
      ),
    ),
    'Common Rust': DiseaseData(
      name: 'Common Rust',
      en: DiseaseDescriptionContent(
        symptoms: [
          'Small round or oval rust-colored spots appear on the leaves.',
          'The spots may become larger and darker as the disease develops.',
          'Severe infection can cause leaves to weaken and dry.',
        ],
        conditions: [
          'Develops well in cool, moist, and humid weather.',
          'Wind can spread the disease, while wet leaves help infection.',
        ],
        management: [
          'Use resistant corn varieties when available.',
          'Remove old infected plant remains after harvest.',
          'Keep the field clean from infected plant materials.',
          'Use recommended fungicides when needed.',
        ],
      ),
      tl: DiseaseDescriptionContent(
        symptoms: [
          'Lumilitaw ang maliliit na bilog o pahabang batik na kulay kalawang sa mga dahon.',
          'Maaaring lumaki at dumilim ang mga batik habang lumalala ang sakit.',
          'Kapag malala, maaaring manghina at matuyo ang mga dahon.',
        ],
        conditions: [
          'Mas mabilis kumalat sa malamig, basa, at mahalumigmig na panahon.',
          'Maaaring kumalat sa hangin at mas madaling makahawa kapag basa ang dahon.',
        ],
        management: [
          'Gumamit ng uri ng mais na matibay sa sakit kung mayroon.',
          'Alisin ang mga lumang halamang may sakit pagkatapos ng ani.',
          'Panatilihing malinis ang taniman mula sa mga halamang may sakit.',
          'Gumamit ng inirerekomendang fungicide kung kinakailangan.',
        ],
      ),
    ),
    'northern-corn-leaf-blight': DiseaseData(
      name: 'Northern Corn Leaf Blight',
      en: DiseaseDescriptionContent(
        symptoms: [
          'Long gray, brown, or tan spots appear on the leaves.',
          'The spots can grow and join together, causing large parts of the leaf to dry.',
          'The disease often starts on the lower leaves and spreads upward.',
        ],
        conditions: [
          'Develops well in warm and humid weather.',
          'Frequent rain and wet leaves can increase the disease.',
          'Infected plant remains can help the disease return.',
        ],
        management: [
          'Use resistant corn varieties when available.',
          'Rotate corn with other crops.',
          'Remove infected plant remains after harvest.',
          'Check the plants regularly, especially during rainy weather.',
          'Use recommended fungicides when needed.',
        ],
      ),
      tl: DiseaseDescriptionContent(
        symptoms: [
          'Lumilitaw ang mahahabang kulay abo, kayumanggi, o kulay-tan na batik sa mga dahon.',
          'Maaaring lumaki at magsama-sama ang mga batik, na nagiging sanhi ng pagkatuyo ng malaking bahagi ng dahon.',
          'Madalas nagsisimula ang sakit sa mga ibabang dahon at kumakalat paitaas.',
        ],
        conditions: [
          'Mas mabilis kumalat sa mainit at mahalumigmig na panahon.',
          'Ang madalas na pag-ulan at basang dahon ay nakakatulong sa pagkalat nito.',
          'Ang mga halamang may sakit na naiwan sa taniman ay maaaring pagmulan muli ng sakit.',
        ],
        management: [
          'Gumamit ng uri ng mais na matibay sa sakit kung mayroon.',
          'Magpalit-palit ng tanim at huwag laging mais ang itanim.',
          'Alisin ang mga halamang may sakit pagkatapos ng ani.',
          'Regular na tingnan ang mga halaman, lalo na kapag tag-ulan.',
          'Gumamit ng inirerekomendang fungicide kung kinakailangan.',
        ],
      ),
    ),
    'Brown Spot': DiseaseData(
      name: 'Brown Spot',
      en: DiseaseDescriptionContent(
        symptoms: [
          'Small yellow spots first appear on the leaves.',
          'The spots become brown or dark brown as the disease develops.',
          'Many spots may appear in lines across the leaves.',
          'Severe infection can reduce healthy green areas of the leaves.',
        ],
        conditions: [
          'Develops well in warm and humid weather.',
          'Frequent rain and wet leaves can increase the disease.',
          'Poor drainage and standing water can favor the disease.',
        ],
        management: [
          'Use resistant corn varieties when available.',
          'Rotate corn with other crops.',
          'Remove infected plant remains after harvest.',
          'Improve drainage and avoid standing water.',
          'Use recommended fungicides when needed.',
        ],
      ),
      tl: DiseaseDescriptionContent(
        symptoms: [
          'Nagsisimula bilang maliliit na dilaw na batik sa mga dahon.',
          'Nagiging kayumanggi o maitim na kayumanggi ang mga batik habang lumalala ang sakit.',
          'Maaaring maraming batik ang makita na parang mga linya sa dahon.',
          'Kapag malala, nababawasan ang malulusog na berdeng bahagi ng dahon.',
        ],
        conditions: [
          'Mas mabilis kumalat sa mainit at mahalumigmig na panahon.',
          'Ang madalas na pag-ulan at basang dahon ay nakakatulong sa sakit.',
          'Mas maaaring magkaroon nito sa lugar na hindi maayos ang daluyan ng tubig.',
        ],
        management: [
          'Gumamit ng uri ng mais na matibay sa sakit kung mayroon.',
          'Magpalit-palit ng tanim at huwag laging mais ang itanim.',
          'Alisin ang mga halamang may sakit pagkatapos ng ani.',
          'Ayusin ang daluyan ng tubig at iwasan ang naiipong tubig.',
          'Gumamit ng inirerekomendang fungicide kung kinakailangan.',
        ],
      ),
    ),
    'Downy Mildew': DiseaseData(
      name: 'Downy Mildew',
      en: DiseaseDescriptionContent(
        symptoms: [
          'Pale yellow or light green stripes appear along the leaf veins.',
          'A white, powdery or downy growth may appear under the leaves.',
          'Infected leaves may become narrow, weak, and yellow.',
          'Severe infection can cause poor plant growth and few or no ears.',
        ],
        conditions: [
          'Develops well in warm and humid weather.',
          'Frequent rain, heavy dew, and wet leaves can increase the disease.',
          'Young corn plants are more likely to be severely affected.',
        ],
        management: [
          'Use resistant corn varieties when available.',
          'Use clean and disease-free seeds.',
          'Remove infected plants to help prevent spreading.',
          'Control grassy weeds around the field.',
          'Rotate corn with other crops.',
          'Use recommended seed treatment or fungicides when needed.',
        ],
      ),
      tl: DiseaseDescriptionContent(
        symptoms: [
          'Lumilitaw ang mapusyaw na dilaw o berdeng guhit sa mga dahon.',
          'Maaaring magkaroon ng puting parang amag sa ilalim ng dahon.',
          'Ang mga dahon ay maaaring maging makitid, mahina, at dilaw.',
          'Kapag malala, maaaring hindi lumaki nang maayos ang halaman at kakaunti o walang mabuo na bunga.',
        ],
        conditions: [
          'Mas mabilis kumalat sa mainit at mahalumigmig na panahon.',
          'Ang madalas na pag-ulan, hamog, at basang dahon ay nakakatulong sa sakit.',
          'Mas madaling maapektuhan nang malala ang mga batang halaman ng mais.',
        ],
        management: [
          'Gumamit ng uri ng mais na matibay sa sakit kung mayroon.',
          'Gumamit ng malinis at walang sakit na binhi.',
          'Alisin ang mga halamang may sakit upang maiwasan ang pagkalat.',
          'Alisin ang mga damo sa paligid ng taniman.',
          'Magpalit-palit ng tanim at huwag laging mais ang itanim.',
          'Gumamit ng inirerekomendang seed treatment o fungicide kung kinakailangan.',
        ],
      ),
    ),
  };

  static const DiseaseData healthy = DiseaseData(
    name: 'Healthy',
    en: DiseaseDescriptionContent(
      symptoms: ['No visible disease symptoms were detected.'],
      conditions: ['The analyzed leaf appears healthy.'],
      management: [
        'Continue regular crop monitoring and good field practices.',
      ],
    ),
    tl: DiseaseDescriptionContent(
      symptoms: ['Walang nakitang palatandaan ng sakit.'],
      conditions: ['Mukhang malusog ang sinuring dahon.'],
      management: [
        'Patuloy na regular na subaybayan ang pananim at panatilihin ang maayos na pangangalaga sa taniman.',
      ],
    ),
  );

  static const DiseaseData nonCornLeaf = DiseaseData(
    name: 'Non-Corn Leaf',
    en: DiseaseDescriptionContent(
      symptoms: ['No corn leaf was recognized in the image.'],
      conditions: [
        'The image may show another plant, an unclear leaf, or a poorly lit subject.',
      ],
      management: [
        'Capture a clear, well-lit image of a corn leaf and try again.',
      ],
    ),
    tl: DiseaseDescriptionContent(
      symptoms: ['Walang nakilalang dahon ng mais sa larawan.'],
      conditions: [
        'Maaaring ibang halaman, malabong dahon, o kulang sa liwanag ang nasa larawan.',
      ],
      management: [
        'Kumuha ng malinaw at maliwanag na larawan ng dahon ng mais at subukan muli.',
      ],
    ),
  );

  static const DiseaseData unknown = DiseaseData(
    name: 'Disease information unavailable',
    en: DiseaseDescriptionContent(
      symptoms: [
        'No disease-specific information is available for this result.'
      ],
      conditions: [
        'The result does not match a supported disease description.'
      ],
      management: [
        'Confirm the result with a local agricultural specialist.',
      ],
    ),
    tl: DiseaseDescriptionContent(
      symptoms: [
        'Walang impormasyong partikular sa sakit para sa resultang ito.'
      ],
      conditions: [
        'Hindi tumutugma ang resulta sa mga suportadong paglalarawan ng sakit.'
      ],
      management: [
        'Kumpirmahin ang resulta sa isang lokal na eksperto sa agrikultura.',
      ],
    ),
  );

  static DiseaseData forName(String name) {
    final normalized = _normalize(name);

    if (normalized.contains('downy mildew') ||
        normalized.contains('downey mildew')) {
      return diseases['Downy Mildew'] ?? unknown;
    }
    if (normalized.contains('gray leaf')) {
      return diseases['Gray Leaf Spot'] ?? unknown;
    }
    if (normalized.contains('common rust') || normalized == 'rust') {
      return diseases['Common Rust'] ?? unknown;
    }
    if (normalized.contains('brown spot') ||
        normalized.contains('physoderma')) {
      return diseases['Brown Spot'] ?? unknown;
    }
    if (normalized == 'corn leaf blight' ||
        normalized == 'northern corn leaf blight' ||
        normalized.contains('leaf blight')) {
      return diseases['northern-corn-leaf-blight'] ?? unknown;
    }
    if (normalized.contains('healthy')) return healthy;
    if (normalized.contains('non corn') ||
        normalized.contains('not corn') ||
        normalized.contains('no corn') ||
        normalized.contains('noncorn')) {
      return nonCornLeaf;
    }
    return unknown;
  }

  static String formattedDescription(
    String name, {
    DiseaseLanguage language = DiseaseLanguage.english,
  }) {
    final disease = forName(name);
    final content = disease.contentFor(language);
    final symptoms = content.symptoms.map((item) => '- $item').join('\n');
    final conditions = content.conditions.map((item) => '- $item').join('\n');
    final management = content.management.map((item) => '- $item').join('\n');
    return '${disease.name}:\n\n'
        'Characteristic Symptoms:\n$symptoms\n\n'
        'Conditions for Disease Development:\n$conditions\n\n'
        'Management and Control:\n$management';
  }

  static String _normalize(String name) {
    return name
        .toLowerCase()
        .replaceAll('-', ' ')
        .replaceAll('_', ' ')
        .replaceAll(RegExp(r'[^a-z0-9\s]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
