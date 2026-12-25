import 'package:flutter/material.dart';
import '../../../app/theme/app_theme.dart';
import '../domain/scanned_medicine_data.dart';

class OcrDebugScreen extends StatelessWidget {
  final ScannedMedicineData scanData;

  const OcrDebugScreen({super.key, required this.scanData});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('OCR Debug Inspector'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SectionCard(
            title: '1. Captured Image (Oriented)',
            child: scanData.imageBytes == null
                ? const Text('No captured image available.')
                : ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      scanData.imageBytes!,
                      height: 200,
                      width: double.infinity,
                      fit: BoxFit.contain,
                    ),
                  ),
          ),
          const SizedBox(height: 12),
          _SectionCard(
            title: '2. Enhanced Image (Pass 2 OCR)',
            child: scanData.enhancedImageBytes == null
                ? const Text('No enhanced image available.')
                : ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      scanData.enhancedImageBytes!,
                      height: 200,
                      width: double.infinity,
                      fit: BoxFit.contain,
                    ),
                  ),
          ),
          const SizedBox(height: 12),
          _SectionCard(
            title: '3. Extraction Summary & Uncertainty',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _KvRow('Brand Name', scanData.brandName ?? 'None selected'),
                _KvRow(
                  'Heuristic Score',
                  '${(scanData.brandConfidence * 100).round()}% (not identity proof)',
                ),
                _KvRow('Generic Name', scanData.genericName ?? 'Not detected'),
                _KvRow('Strength', scanData.strength ?? 'Not detected'),
                _KvRow('Dosage Form', scanData.dosageForm ?? 'Not detected'),
                _KvRow('Expiry Date', scanData.expiryDate ?? 'Not detected'),
                _KvRow('Batch Number', scanData.batchNumber ?? 'Not detected'),
                _KvRow(
                  'Uncertain Fields',
                  scanData.uncertainFields.isEmpty
                      ? 'None'
                      : scanData.uncertainFields.join(', '),
                ),
                const SizedBox(height: 8),
                Text(
                  'Reason: ${scanData.extractionReason.isEmpty ? "N/A" : scanData.extractionReason}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _SectionCard(
            title:
                '4. Detected Text Blocks (${scanData.detectedBlocks.length})',
            child: scanData.detectedBlocks.isEmpty
                ? const Text('No individual text blocks recorded.')
                : Column(
                    children: scanData.detectedBlocks.map((b) {
                      return Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: b.isLikelyBrand
                              ? AppTheme.primaryTeal.withValues(alpha: 0.12)
                              : Colors.grey.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(10),
                          border: b.isLikelyBrand
                              ? Border.all(color: AppTheme.primaryTeal)
                              : null,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              b.text,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${b.passLabel} • pos(${b.left.toStringAsFixed(0)}, ${b.top.toStringAsFixed(0)}) '
                              '• size(${b.width.toStringAsFixed(0)}×${b.height.toStringAsFixed(0)}) '
                              '• angle(${b.angle.toStringAsFixed(1)}°)',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            if (b.note != null)
                              Text(
                                b.note!,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppTheme.primaryTeal,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
          ),
          const SizedBox(height: 12),
          _SectionCard(
            title: '5. Complete Raw OCR Output',
            child: SelectableText(
              scanData.rawOcrText.isEmpty
                  ? 'No text extracted by OCR.'
                  : scanData.rawOcrText,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget child;

  const _SectionCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: AppTheme.primaryTeal,
                  ),
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

class _KvRow extends StatelessWidget {
  final String label;
  final String value;

  const _KvRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
