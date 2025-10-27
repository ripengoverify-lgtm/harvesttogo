import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RememberMe extends StatefulWidget {
  final bool initialValue;
  final ValueChanged<bool> onChanged;

  const RememberMe({
    Key? key,
    required this.initialValue,
    required this.onChanged,
  }) : super(key: key);

  @override
  _RememberMeState createState() => _RememberMeState();
}

class _RememberMeState extends State<RememberMe> {
  late bool _isChecked;

  @override
  void initState() {
    super.initState();
    _isChecked = widget.initialValue;
  }

  Future<void> _onRememberMeChanged(bool? value) async {
    setState(() {
      _isChecked = value ?? false;
    });
    widget.onChanged(_isChecked);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('remember_me', _isChecked);
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _onRememberMeChanged(!_isChecked),
      borderRadius: BorderRadius.circular(8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 24,
            width: 24,
            child: Transform.scale(
              scale: 0.9,
              child: Checkbox(
                value: _isChecked,
                onChanged: _onRememberMeChanged,
                activeColor: const Color(0xFF347928),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
                side: BorderSide(
                  color: const Color(0xFF347928).withOpacity(0.6),
                  width: 1.5,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'Remember Me',
            style: TextStyle(
              color: const Color(0xFF347928).withOpacity(0.8),
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

Future<bool> getRememberMeValue() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getBool('remember_me') ?? false;
}
