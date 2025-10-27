import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class EditField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool isPassword;
  final bool readOnly;
  final bool isRequired;
  final VoidCallback? onTap;
  final String? Function(String?)? validator;
  final bool enabled;
  final String fieldHeader;
  final double? flex;

  const EditField({
    Key? key,
    required this.controller,
    required this.label,
    required this.icon,
    required this.fieldHeader,
    this.isPassword = false,
    this.readOnly = false,
    this.isRequired = true,
    this.onTap,
    this.validator,
    this.enabled = true,
    this.flex,
  }) : super(key: key);

  @override
  State<EditField> createState() => _EditFieldState();
}

class _EditFieldState extends State<EditField> {
  late int? maxLength;
  late bool _obscurePassword;

  @override
  void initState() {
    super.initState();
    maxLength = _getMaxLength();
    _obscurePassword = widget.isPassword;
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    super.dispose();
  }

  void _onTextChanged() {
    if (maxLength != null) {
      setState(() {}); // Update character count display
    }
  }

  String _getCleanText() {
    if (widget.label.toLowerCase().contains('mobile')) {
      return widget.controller.text.replaceAll(RegExp(r'\D'), '');
    }
    return widget.controller.text.replaceAll(RegExp(r'[^a-zA-Z]'), '');
  }

  int? _getMaxLength() {
    if (widget.label.toLowerCase().contains('first name') || 
        widget.label.toLowerCase().contains('last name')) {
      return 15;
    }
    if (widget.label.toLowerCase().contains('mobile')) {
      return 11;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 12, bottom: 8),
          child: Text(
            widget.fieldHeader,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: Color(0xFF347928),
            ),
          ),
        ),
        Container(
          margin: const EdgeInsets.only(bottom: 16.0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.1),
                spreadRadius: 1,
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: TextFormField(
            controller: widget.controller,
            obscureText: _obscurePassword,
            readOnly: widget.readOnly,
            onTap: widget.onTap,
            enabled: widget.enabled,
            style: TextStyle(
              fontSize: widget.label.toLowerCase().contains('name') 
                  ? 14 
                  : widget.label.toLowerCase().contains('email') 
                      ? 11 
                      : 13,
              color: widget.label.toLowerCase().contains('email') ||
                     widget.label.toLowerCase().contains('municipality') ||
                     widget.label.toLowerCase().contains('province')
                  ? Colors.black87
                  : null,
            ),
            inputFormatters: [
              if (widget.label.toLowerCase().contains('name')) 
                FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z]')),
              if (widget.label.toLowerCase().contains('mobile')) 
                FilteringTextInputFormatter.digitsOnly,
              if (maxLength != null)
                LengthLimitingTextInputFormatter(maxLength),
            ],
            validator: widget.validator ?? (value) {
              if (value == null || value.isEmpty) {
                return widget.isRequired ? 'This field is required' : null;
              }
              String cleanValue = _getCleanText();
              // Name validation: 15 characters max, letters only
              if (widget.label.toLowerCase().contains('name')) {
                if (cleanValue.length > 15) {
                  return 'Maximum 15 characters allowed';
                }
                if (!RegExp(r'^[a-zA-Z]+$').hasMatch(cleanValue)) {
                  return 'Only letters are allowed';
                }
              }
              // Mobile validation: must start with 09, 11 digits
              if (widget.label.toLowerCase().contains('mobile')) {
                if (!cleanValue.startsWith('09')) {
                  return 'Must start with 09';
                }
                if (cleanValue.length != 11) {
                  return 'Must be exactly 11 digits';
                }
              }
              return null;
            },
            onChanged: (value) {
              if (maxLength != null) {
                setState(() {}); // Update counter
              }
            },
            decoration: InputDecoration(
              // Remove floating label
              floatingLabelBehavior: FloatingLabelBehavior.never,
              hintText: widget.label,
              hintStyle: TextStyle(
                color: Colors.grey[600],
                fontWeight: FontWeight.normal,
              ),
              // Add content padding to ensure text is fully visible
              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
              prefixIcon: Container(
                margin: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF347928).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  widget.icon,
                  color: const Color(0xFF347928),
                  size: 20,
                ),
              ),
              // Add suffix icon for password visibility toggle or text for character count
              suffixIcon: widget.isPassword
                  ? IconButton(
                      icon: Icon(
                        _obscurePassword ? Icons.visibility_off : Icons.visibility,
                        color: const Color(0xFF347928),
                        size: 20,
                      ),
                      onPressed: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                    )
                  : null,
              suffixText: !widget.isPassword && maxLength != null ? '${_getCleanText().length}/$maxLength' : null,
              suffixStyle: const TextStyle(
                color: Color(0xFF347928),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
              // Hide inline error messages
              errorStyle: const TextStyle(
                height: 0,
                fontSize: 0,
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: Colors.red,
                  width: 1.5,
                ),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: Color(0xFF347928),
                  width: 1.5,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}