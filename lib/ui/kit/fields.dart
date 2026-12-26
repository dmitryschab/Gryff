import 'package:flutter/services.dart';

import '../theme.dart';
import 'material.dart';

/// A text input with its label above, so the label stays visible.
class GField extends StatelessWidget {
  const GField({
    super.key,
    this.label,
    this.hint,
    this.help,
    this.error,
    this.icon,
    this.trailing,
    this.controller,
    this.initialValue,
    this.focusNode,
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.readOnly = false,
    this.enabled = true,
    this.autofocus = false,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.autofillHints,
    this.maxLines = 1,
    this.maxLength,
  });

  final String? label;
  final String? hint;

  /// Quiet text below, replaced by [error].
  final String? help;

  /// Says what to do next, for example "Enter a house number".
  final String? error;
  final IconData? icon;
  final Widget? trailing;

  /// Use either [controller] or [initialValue].
  final TextEditingController? controller;
  final String? initialValue;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// With [readOnly]: the field opens something, for example a search page.
  final VoidCallback? onTap;
  final bool readOnly;
  final bool enabled;
  final bool autofocus;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;
  final int maxLines;
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: GRadius.controlAll,
      borderSide: width == 0
          ? BorderSide.none
          : BorderSide(color: color, width: width),
    );
    final below = error ?? help;
    final field = TextFormField(
      controller: controller,
      initialValue: initialValue,
      focusNode: focusNode,
      onChanged: onChanged,
      onFieldSubmitted: onSubmitted,
      onTap: onTap,
      // The number pad of an iPhone has no key that closes it.
      onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      readOnly: readOnly,
      enabled: enabled,
      autofocus: autofocus,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      textCapitalization: textCapitalization,
      inputFormatters: inputFormatters,
      autofillHints: autofillHints,
      minLines: 1,
      maxLines: maxLines,
      maxLength: maxLength,
      style: GText.body.copyWith(color: enabled ? p.text : p.secondary),
      decoration: InputDecoration(
        filled: true,
        fillColor: p.fill,
        hoverColor: Colors.transparent,
        counterText: '',
        hintText: hint,
        hintMaxLines: 1,
        hintStyle: GText.body.copyWith(color: p.secondary),
        contentPadding: EdgeInsets.fromLTRB(icon == null ? 16 : 0, 16, 16, 16),
        prefixIcon: icon == null
            ? null
            : Padding(
                padding: const EdgeInsets.only(left: 14, right: 6),
                child: Icon(
                  icon,
                  size: 22,
                  color: error == null ? p.text : p.bad,
                ),
              ),
        prefixIconConstraints: const BoxConstraints(minHeight: 48),
        suffixIcon: trailing,
        suffixIconConstraints: const BoxConstraints(
          minWidth: 48,
          minHeight: 48,
        ),
        enabledBorder: border(p.bad, error == null ? 0 : 2),
        disabledBorder: border(p.line, 0),
        focusedBorder: border(error == null ? p.accent : p.bad, 2),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          ExcludeSemantics(
            child: Text(
              label!,
              style: GText.smallStrong.copyWith(color: p.text),
            ),
          ),
          const SizedBox(height: 6),
        ],
        if (label == null) field else Semantics(label: label, child: field),
        if (below != null) ...[
          const SizedBox(height: 6),
          Semantics(
            liveRegion: error != null,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 6, top: 1),
                    child: Icon(Icons.error_rounded, size: 18, color: p.bad),
                  ),
                Expanded(
                  child: Text(
                    below,
                    style: GText.small.copyWith(
                      color: error == null ? p.secondary : p.bad,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
