import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../domain/scanned_medicine_data.dart';
import 'ocr_debug_screen.dart';

class MedicineVerificationScreen extends StatefulWidget {
  final ScannedMedicineData scanData;

  const MedicineVerificationScreen({
    super.key,
    required this.scanData,
  });

  @override
  State<MedicineVerificationScreen> createState() =>
      _MedicineVerificationScreenState();
}

class _MedicineVerificationScreenState
    extends State<MedicineVerificationScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _brandCtrl;
  late final TextEditingController _genericCtrl;
  late final TextEditingController _strengthCtrl;
  late final TextEditingController _formCtrl;
  late final TextEditingController _mfgCtrl;
  late final TextEditingController _expiryCtrl;
  late final TextEditingController _batchCtrl;

  bool _editMode = false;
  bool _confirmedAccuracy = false;

  @override
  void initState() {
    super.initState();
    final d = widget.scanData;
    _brandCtrl = TextEditingController(text: d.brandName ?? '');
    _genericCtrl = TextEditingController(text: d.genericName ?? '');
    _strengthCtrl = TextEditingController(text: d.strength ?? '');
    _formCtrl = TextEditingController(text: d.dosageForm ?? '');
    _mfgCtrl = TextEditingController(text: d.manufacturer ?? '');
    _expiryCtrl = TextEditingController(text: d.expiryDate ?? '');
    _batchCtrl = TextEditingController(text: d.batchNumber ?? '');
    if (!d.hasConfidentBrandName) {
      _editMode = true;
    }
  }

  @override
  void dispose() {
    _brandCtrl.dispose();
    _genericCtrl.dispose();
    _strengthCtrl.dispose();
    _formCtrl.dispose();
    _mfgCtrl.dispose();
    _expiryCtrl.dispose();
    _batchCtrl.dispose();
    super.dispose();
  }

  void _confirmAndContinue() {
    if (!_formKey.currentState!.validate()) return;
    if (!_confirmedAccuracy) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please check the confirmation box verifying all details against your packaging or prescription.',
          ),
        ),
      );
      return;
    }

    final result = widget.scanData.copyWith(
      brandName: _brandCtrl.text.trim(),
      genericName:
          _genericCtrl.text.trim().isEmpty ? null : _genericCtrl.text.trim(),
      strength:
          _strengthCtrl.text.trim().isEmpty ? null : _strengthCtrl.text.trim(),
      dosageForm: _formCtrl.text.trim().isEmpty ? null : _formCtrl.text.trim(),
      manufacturer: _mfgCtrl.text.trim().isEmpty ? null : _mfgCtrl.text.trim(),
      expiryDate:
          _expiryCtrl.text.trim().isEmpty ? null : _expiryCtrl.text.trim(),
      batchNumber:
          _batchCtrl.text.trim().isEmpty ? null : _batchCtrl.text.trim(),
      isUserVerified: true,
    );
    context.pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.scanData;
    final hasMultiple = d.possibleBrandNames.length > 1;
    final unclearName = !d.hasConfidentBrandName && !hasMultiple;

    return Scaffold(
      appBar: AppBar(
        title: const Text('MEDICINE INFORMATION'),
        actions: [
          IconButton(
            tooltip: 'OCR Debug Info',
            icon: const Icon(Icons.bug_report_outlined),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => OcrDebugScreen(scanData: d),
                ),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.dangerRed.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppTheme.dangerRed.withValues(alpha: 0.35),
                      ),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.warning_amber_rounded,
                            color: AppTheme.dangerRed),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Please verify all medicine information against the original packaging or prescription. Text recognition may produce errors.',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (d.imageBytes != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.memory(
                        d.imageBytes!,
                        height: 180,
                        width: double.infinity,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (unclearName) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.warningAmber.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            d.hasReadableText
                                ? 'OCR read text from the package. Please tap the medicine name below or edit it manually:'
                                : 'No readable text was found in this photo. Please retake in better lighting or enter the medicine name manually.',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          if (d.allReadableLines.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: d.allReadableLines.take(12).map((line) {
                                return ActionChip(
                                  label: Text(line),
                                  onPressed: () {
                                    setState(() {
                                      _brandCtrl.text = line;
                                      _editMode = true;
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (hasMultiple) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Multiple possible medicine names detected. Select and verify the correct name:',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: d.possibleBrandNames.map((name) {
                                return ActionChip(
                                  label: Text(name),
                                  onPressed: () {
                                    setState(() {
                                      _brandCtrl.text = name;
                                      _editMode = true;
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (d.isExpired) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.dangerRed.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Warning: The detected expiry date (${d.expiryDate}) appears to be in the past. Please inspect the physical package carefully.',
                        style: const TextStyle(
                          color: AppTheme.dangerRed,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _VerifiedField(
                            label: 'Brand Name *',
                            controller: _brandCtrl,
                            originalExtracted: d.brandName,
                            isUncertain: d.uncertainFields.contains('brandName'),
                            readOnly: !_editMode,
                            requiredField: true,
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          _VerifiedField(
                            label: 'Generic Name',
                            controller: _genericCtrl,
                            originalExtracted: d.genericName,
                            isUncertain: d.uncertainFields.contains('genericName'),
                            readOnly: !_editMode,
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          _VerifiedField(
                            label: 'Strength',
                            controller: _strengthCtrl,
                            originalExtracted: d.strength,
                            isUncertain: d.uncertainFields.contains('strength'),
                            readOnly: !_editMode,
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          _VerifiedField(
                            label: 'Dosage Form',
                            controller: _formCtrl,
                            originalExtracted: d.dosageForm,
                            isUncertain: d.uncertainFields.contains('dosageForm'),
                            readOnly: !_editMode,
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          _VerifiedField(
                            label: 'Manufacturer',
                            controller: _mfgCtrl,
                            originalExtracted: d.manufacturer,
                            isUncertain: d.uncertainFields.contains('manufacturer'),
                            readOnly: !_editMode,
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          _VerifiedField(
                            label: 'Expiry Date',
                            controller: _expiryCtrl,
                            originalExtracted: d.expiryDate,
                            isUncertain: d.uncertainFields.contains('expiryDate'),
                            readOnly: !_editMode,
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          _VerifiedField(
                            label: 'Batch Number',
                            controller: _batchCtrl,
                            originalExtracted: d.batchNumber,
                            isUncertain: d.uncertainFields.contains('batchNumber'),
                            readOnly: !_editMode,
                            onChanged: (_) => setState(() {}),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (d.rawOcrText.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Card(
                      child: ExpansionTile(
                        title: const Text('Raw Detected Label Text'),
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(14),
                            child: SelectableText(d.rawOcrText),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  CheckboxListTile(
                    value: _confirmedAccuracy,
                    onChanged: (v) =>
                        setState(() => _confirmedAccuracy = v ?? false),
                    controlAffinity: ListTileControlAffinity.leading,
                    title: const Text(
                      'I confirm that I verified these medicine details against the physical packaging or prescription.',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      FilledButton.icon(
                        onPressed: _confirmAndContinue,
                        icon: const Icon(Icons.check_circle_outline),
                        label: const Text('Confirm and Continue'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => setState(() => _editMode = !_editMode),
                        icon: Icon(_editMode
                            ? Icons.visibility_outlined
                            : Icons.edit_outlined),
                        label: Text(
                            _editMode ? 'Lock Fields' : 'Edit Information'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _VerifiedField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String? originalExtracted;
  final bool isUncertain;
  final bool readOnly;
  final bool requiredField;
  final ValueChanged<String> onChanged;

  const _VerifiedField({
    required this.label,
    required this.controller,
    required this.originalExtracted,
    required this.readOnly,
    required this.onChanged,
    this.isUncertain = false,
    this.requiredField = false,
  });

  @override
  Widget build(BuildContext context) {
    final current = controller.text.trim();
    final isNotDetected =
        (originalExtracted == null || originalExtracted!.trim().isEmpty) &&
            current.isEmpty;
    final isUserEdited = current.isNotEmpty && current != (originalExtracted ?? '');

    final String statusText;
    final Color statusColor;
    if (isNotDetected) {
      statusText = 'Not detected – Please enter manually.';
      statusColor = AppTheme.warningAmber;
    } else if (isUserEdited) {
      statusText = 'User-confirmed';
      statusColor = AppTheme.successGreen;
    } else if (isUncertain) {
      statusText = 'Uncertain – Please verify';
      statusColor = AppTheme.warningAmber;
    } else {
      statusText = 'Extracted (unverified)';
      statusColor = AppTheme.secondaryBlue;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(
              statusText,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: statusColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          readOnly: readOnly,
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: 'Not detected – Please enter manually.',
            enabledBorder: isUncertain && !isUserEdited
                ? OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide:
                        const BorderSide(color: AppTheme.warningAmber, width: 2),
                  )
                : null,
          ),
          validator: requiredField
              ? (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Medicine name is required';
                  }
                  return null;
                }
              : null,
        ),
      ],
    );
  }
}
