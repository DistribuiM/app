import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class SeletorImagem extends StatefulWidget {
  final Function(XFile) onImageSelected;
  final VoidCallback? onImageRemoved;

  const SeletorImagem({
    super.key,
    required this.onImageSelected,
    this.onImageRemoved,
  });

  @override
  State<SeletorImagem> createState() => _SeletorImagemState();
}

class _SeletorImagemState extends State<SeletorImagem> {
  XFile? _imagemSelecionada;
  final ImagePicker _picker = ImagePicker();

  Future<void> _escolherImagem() async {
    final XFile? imagem = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 70,
    );

    if (imagem != null) {
      setState(() {
        _imagemSelecionada = imagem;
      });
      widget.onImageSelected(_imagemSelecionada!);
    }
  }

  void _removerImagem() {
    setState(() => _imagemSelecionada = null);
    widget.onImageRemoved?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          height: 200,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _imagemSelecionada != null
                  ? (kIsWeb
                        ? Image.network(
                            _imagemSelecionada!.path,
                            fit: BoxFit.cover,
                          )
                        : Image.file(
                            File(_imagemSelecionada!.path),
                            fit: BoxFit.cover,
                          ))
                  : Container(
                      color: Colors.grey[300],
                      child: const Icon(
                        Icons.image,
                        size: 50,
                        color: Colors.grey,
                      ),
                    ),
              if (_imagemSelecionada != null && widget.onImageRemoved != null)
                Positioned(
                  top: 8,
                  right: 8,
                  child: IconButton.filled(
                    tooltip: 'Remover comprovante',
                    onPressed: _removerImagem,
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: _escolherImagem,
          icon: const Icon(Icons.upload_file),
          label: const Text('Anexar Comprovante'),
        ),
      ],
    );
  }
}
