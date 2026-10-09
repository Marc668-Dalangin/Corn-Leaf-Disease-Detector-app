import 'package:flutter/material.dart';

import '../data/disease_data.dart';

class DiseaseDetailsTable extends StatefulWidget {
  const DiseaseDetailsTable({
    super.key,
    required this.diseaseName,
  });

  final String diseaseName;

  @override
  State<DiseaseDetailsTable> createState() => _DiseaseDetailsTableState();
}

class _DiseaseDetailsTableState extends State<DiseaseDetailsTable> {
  DiseaseLanguage _language = DiseaseLanguage.english;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final content =
        DiseaseData.forName(widget.diseaseName).contentFor(_language);
    final categoryLabels = _language == DiseaseLanguage.english
        ? const ['Symptoms', 'Conditions', 'Management & Control']
        : const [
            'Mga Sintomas',
            'Mga Kondisyon',
            'Pamamahala at Pagkontrol'
          ];
    final sectionItems = [
      content.symptoms,
      content.conditions,
      content.management,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: SegmentedButton<DiseaseLanguage>(
            segments: const [
              ButtonSegment(
                value: DiseaseLanguage.english,
                label: Text('English'),
              ),
              ButtonSegment(
                value: DiseaseLanguage.tagalog,
                label: Text('Tagalog'),
              ),
            ],
            selected: {_language},
            showSelectedIcon: false,
            onSelectionChanged: (selection) {
              setState(() => _language = selection.first);
            },
          ),
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Table(
            columnWidths: const {
              0: FlexColumnWidth(0.85),
              1: FlexColumnWidth(2.15),
            },
            border: TableBorder.all(
              color: colorScheme.outlineVariant,
              borderRadius: BorderRadius.circular(12),
            ),
            children: List.generate(sectionItems.length, (index) {
              final isShaded = index.isEven;
              return TableRow(
                decoration: BoxDecoration(
                  color: isShaded
                      ? colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.45)
                      : colorScheme.surface,
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      categoryLabels[index],
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: colorScheme.onSurface,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: sectionItems[index]
                          .map(
                            (item) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: 7,
                                      right: 8,
                                    ),
                                    child: Icon(
                                      Icons.circle,
                                      size: 5,
                                      color: colorScheme.primary,
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      item,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color:
                                                colorScheme.onSurfaceVariant,
                                            height: 1.4,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                          .toList(growable: false),
                    ),
                  ),
                ],
              );
            }),
          ),
        ),
      ],
    );
  }
}
