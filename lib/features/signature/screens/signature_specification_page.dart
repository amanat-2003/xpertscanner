import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/route_paths.dart';
import '../../../core/error/error_handler.dart';
import '../../../core/utils/file_utils.dart';
import '../../../core/widgets/bouncy_tap_button.dart';
import '../../library/models/scan_model.dart';
import '../models/signature_model.dart';
import '../providers/signature_provider.dart';

class SignatureSpecificationPage extends StatefulWidget {
  final ScanModel scan;

  const SignatureSpecificationPage({super.key, required this.scan});

  @override
  State<SignatureSpecificationPage> createState() => _SignatureSpecificationPageState();
}

class _SignatureSpecificationPageState extends State<SignatureSpecificationPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _initialsController = TextEditingController();

  String? _signatureImagePath;
  String? _companyStampPath;
  bool _isSaving = false;

  bool _hasLoadedInitialData = false;
  late final SignatureProvider _signatureProvider;

  @override
  void initState() {
    super.initState();
    _signatureProvider = context.read<SignatureProvider>();
    _signatureProvider.addListener(_onSignatureUpdated);
    
    // Initial check
    _onSignatureUpdated();

    // Fetch if it hasn't started
    if (_signatureProvider.currentSignature == null && !_signatureProvider.isLoading) {
      _signatureProvider.fetchSignature();
    }
  }

  void _onSignatureUpdated() {
    if (_hasLoadedInitialData) return;
    
    if (!_signatureProvider.isLoading) {
      final sig = _signatureProvider.currentSignature;
      if (sig != null) {
        _nameController.text = sig.fullName;
        if (sig.initials != null) {
          _initialsController.text = sig.initials!;
        }
        if (mounted) {
          setState(() {
            _signatureImagePath = sig.localSignatureImagePath;
            _companyStampPath = sig.localCompanyStampPath;
          });
        }
      }
      if (mounted) {
        setState(() {
          _hasLoadedInitialData = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _signatureProvider.removeListener(_onSignatureUpdated);
    _nameController.dispose();
    _initialsController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(bool isStamp) async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: [
          'jpg', 'jpeg', 'png', 'webp', 'heic', 'heif', 'bmp', 'gif', 'tiff', 'tif'
        ],
        allowMultiple: false,
      );

      if (result != null && result.files.single.path != null) {
        setState(() {
          if (isStamp) {
            _companyStampPath = result.files.single.path;
          } else {
            _signatureImagePath = result.files.single.path;
          }
        });
      }
    } catch (e) {
      if (mounted) ErrorHandler.handle(context, e);
    }
  }

  Future<void> _handleApply() async {
    if (!_formKey.currentState!.validate()) return;
    
    setState(() => _isSaving = true);

    try {
      final targetDir = await FileUtils.pickedSignaturesDir;
      
      final (finalSignaturePath, finalStampPath, didCopyNewFiles) = 
          await _movePickedImagesToPermanentLocation(targetDir);

      if (didCopyNewFiles) {
        await _clearFilePickerCache();
      }

      await _createSignatureRecordInDB(finalSignaturePath, finalStampPath);

      _pushReplacement();
    } catch (e) {
      if (mounted) {
        ErrorHandler.handle(context, e);
        setState(() => _isSaving = false);
      }
    }
  }

  Future<(String?, String?, bool)> _movePickedImagesToPermanentLocation(Directory targetDir) async {
    String? finalSignaturePath = _signatureImagePath;
    String? finalStampPath = _companyStampPath;
    bool didCopyNewFiles = false;

    if (_signatureImagePath != null && !_signatureImagePath!.contains(targetDir.path)) {
      final ext = _signatureImagePath!.split('.').last;
      final newPath = '${targetDir.path}/${const Uuid().v4()}.$ext';
      await File(_signatureImagePath!).copy(newPath);
      finalSignaturePath = newPath;
      didCopyNewFiles = true;
    }

    if (_companyStampPath != null && !_companyStampPath!.contains(targetDir.path)) {
      final ext = _companyStampPath!.split('.').last;
      final newPath = '${targetDir.path}/${const Uuid().v4()}.$ext';
      await File(_companyStampPath!).copy(newPath);
      finalStampPath = newPath;
      didCopyNewFiles = true;
    }

    return (finalSignaturePath, finalStampPath, didCopyNewFiles);
  }

  Future<void> _clearFilePickerCache() async {
    await FilePicker.clearTemporaryFiles();
  }

  Future<void> _createSignatureRecordInDB(String? finalSignaturePath, String? finalStampPath) async {
    final provider = context.read<SignatureProvider>();
    final existingId = provider.currentSignature?.id ?? const Uuid().v4();
    
    final newSignature = SignatureModel(
      id: existingId,
      userId: '', 
      fullName: _nameController.text.trim(),
      initials: _initialsController.text.trim().isEmpty ? null : _initialsController.text.trim(),
      localSignatureImagePath: finalSignaturePath,
      localCompanyStampPath: finalStampPath,
    );

    await provider.upsertSignature(newSignature);
  }

  void _pushReplacement() {
    if (mounted) {
      context.pushReplacement(
        RoutePaths.scanPlacement, 
        extra: widget.scan,
      );
    }
  }

  Widget _buildImagePicker(String title, String? currentPath, bool isStamp) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        InkWell(
          onTap: () => _pickImage(isStamp),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: 120,
            width: double.infinity,
            decoration: BoxDecoration(
              border: Border.all(color: Theme.of(context).dividerColor),
              borderRadius: BorderRadius.circular(12),
              color: Theme.of(context).scaffoldBackgroundColor,
            ),
            child: currentPath != null
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      File(currentPath),
                      fit: BoxFit.contain,
                    ),
                  )
                : const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(LucideIcons.imagePlus, size: 32, color: Colors.grey),
                      SizedBox(height: 8),
                      Text('Tap to pick image', style: TextStyle(color: Colors.grey)),
                    ],
                  ),
          ),
        ),
        if (currentPath != null) ...[
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () {
                setState(() {
                  if (isStamp) {
                    _companyStampPath = null;
                  } else {
                    _signatureImagePath = null;
                  }
                });
              },
              icon: const Icon(LucideIcons.trash2, size: 16),
              label: const Text('Remove'),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
            ),
          ),
        ]
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Signature Details'),
      ),
      body: !_hasLoadedInitialData
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(24.0),
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Full Name *',
                  hintText: 'e.g. Amanat Singh',
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Full name is required';
                  }
                  return null;
                },
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _initialsController,
                decoration: const InputDecoration(
                  labelText: 'Initials (Optional)',
                  hintText: 'e.g. AS',
                ),
                textInputAction: TextInputAction.done,
              ),
              const SizedBox(height: 32),
              _buildImagePicker('Signature Photo (Optional)', _signatureImagePath, false),
              const SizedBox(height: 24),
              _buildImagePicker('Company Stamp Photo (Optional)', _companyStampPath, true),
              const SizedBox(height: 40),
              BouncyTapButton(
                variant: ButtonVariant.primary,
                onPressed: _isSaving ? null : _handleApply,
                child: _isSaving 
                    ? const SizedBox(
                        height: 24, 
                        width: 24, 
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                      )
                    : const Text('Apply'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
