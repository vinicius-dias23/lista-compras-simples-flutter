import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';

void main() {
  runApp(const MeuApp());
}

class MeuApp extends StatelessWidget {
  const MeuApp({super.key});

  @override
  Widget build(BuildContext context) {
    final baseTheme = ThemeData(
      colorSchemeSeed: Colors.blue,
      useMaterial3: true,
      brightness: Brightness.light,
    );

    return MaterialApp(
      title: 'Lista de Compras',
      theme: baseTheme.copyWith(
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          showCloseIcon: true,
        ),
        appBarTheme: const AppBarTheme(centerTitle: true),
        cardTheme: CardThemeData(
          elevation: 2,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      home: const PaginaInicial(),
    );
  }
}

// Modelo de Item com categoria e status
class ItemCompra {
  final String titulo;
  final String categoriaId;
  final bool comprado;

  ItemCompra({
    required this.titulo,
    required this.categoriaId,
    required this.comprado,
  });

  ItemCompra copyWith({String? titulo, String? categoriaId, bool? comprado}) {
    return ItemCompra(
      titulo: titulo ?? this.titulo,
      categoriaId: categoriaId ?? this.categoriaId,
      comprado: comprado ?? this.comprado,
    );
  }

  Map<String, dynamic> toMap() => {
        'titulo': titulo,
        'categoriaId': categoriaId,
        'comprado': comprado,
      };

  static ItemCompra fromMap(Map<String, dynamic> map) => ItemCompra(
        titulo: map['titulo'] as String,
        categoriaId: map['categoriaId'] as String,
        comprado: map['comprado'] as bool,
      );
}

// Catálogo simples de categorias
class Categoria {
  final String id;
  final String nome;
  final IconData icone;
  final Color cor;

  const Categoria({
    required this.id,
    required this.nome,
    required this.icone,
    required this.cor,
  });
}

const categoriasPadrao = <Categoria>[
  Categoria(id: 'geral', nome: 'Geral', icone: Icons.category, cor: Colors.blue),
  Categoria(id: 'mercado', nome: 'Mercado', icone: Icons.shopping_basket, cor: Colors.green),
  Categoria(id: 'hortifruti', nome: 'Hortifruti', icone: Icons.eco, cor: Colors.teal),
  Categoria(id: 'bebidas', nome: 'Bebidas', icone: Icons.local_drink, cor: Colors.indigo),
  Categoria(id: 'higiene', nome: 'Higiene', icone: Icons.soap, cor: Colors.purple),
  Categoria(id: 'limpeza', nome: 'Limpeza', icone: Icons.cleaning_services, cor: Colors.orange),
];

Categoria getCategoriaById(String id) =>
    categoriasPadrao.firstWhere((c) => c.id == id, orElse: () => categoriasPadrao.first);

class PaginaInicial extends StatefulWidget {
  const PaginaInicial({super.key});

  @override
  State<PaginaInicial> createState() => _PaginaInicialState();
}

class _PaginaInicialState extends State<PaginaInicial> with TickerProviderStateMixin {
  // Estado
  final TextEditingController controladorTexto = TextEditingController();
  String categoriaSelecionadaId = categoriasPadrao.first.id;

  final GlobalKey<AnimatedListState> _listKey = GlobalKey<AnimatedListState>();

  // Dados com persistência
  List<ItemCompra> itens = [];
  bool carregando = true;

  // Busca e filtros
  String busca = '';
  String? filtroCategoriaId; // null = todas
  bool? filtroComprado; // null = todos, true = comprados, false = não comprados

  // Persistência (SharedPreferences)
  static const String kKeyStorage = 'lista_compras_v2';

  @override
  void initState() {
    super.initState();
    _carregarDados();
  }

  Future<void> _carregarDados() async {
    final prefs = await SharedPreferences.getInstance();
    final str = prefs.getString(kKeyStorage);
    if (str != null) {
      final lista = (json.decode(str) as List)
          .map((e) => ItemCompra.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
      setState(() {
        itens = lista;
        carregando = false;
      });
    } else {
      setState(() {
        carregando = false;
      });
    }
  }

  Future<void> _salvarDados() async {
    final prefs = await SharedPreferences.getInstance();
    final str = json.encode(itens.map((e) => e.toMap()).toList());
    await prefs.setString(kKeyStorage, str);
  }

  // Lógica de filtro e busca
  List<ItemCompra> get itensFiltrados {
    return itens.where((item) {
      final matchBusca = busca.isEmpty ||
          item.titulo.toLowerCase().contains(busca.toLowerCase().trim());
      final matchCategoria =
          (filtroCategoriaId == null) || (item.categoriaId == filtroCategoriaId);
      final matchComprado = (filtroComprado == null) || (item.comprado == filtroComprado);
      return matchBusca && matchCategoria && matchComprado;
    }).toList();
  }

  // Estatísticas
  int get total => itens.length;
  int get comprados => itens.where((e) => e.comprado).length;
  int get restantes => itens.where((e) => !e.comprado).length;

  // Ações
  void adicionarItem() {
    final texto = controladorTexto.text.trim();
    if (texto.isEmpty) return;

    // Evitar duplicados ignorando caixa e espaços
    final existe = itens.any((e) => e.titulo.toLowerCase() == texto.toLowerCase());
    if (existe) {
      _mostrarMensagem('Este item já está na sua lista!');
      return;
    }

    final novo = ItemCompra(
      titulo: texto,
      categoriaId: categoriaSelecionadaId,
      comprado: false,
    );

    setState(() {
      itens.insert(0, novo);
      controladorTexto.clear();
    });

    // Animação na AnimatedList
    _listKey.currentState?.insertItem(0, duration: const Duration(milliseconds: 300));

    _salvarDados();
    _mostrarMensagem('Item "$texto" adicionado!');
  }

  void removerItem(int indexGlobal) {
    final itemRemovido = itens[indexGlobal];

    setState(() {
      final removed = itens.removeAt(indexGlobal);
      _salvarDados();
      // Animate removal
      _listKey.currentState?.removeItem(
        indexGlobal,
        (context, animation) => _buildAnimatedTile(removed, animation),
        duration: const Duration(milliseconds: 300),
      );
    });

    _mostrarMensagem('Item "${itemRemovido.titulo}" removido!');
  }

  void marcarComoComprado(int indexGlobal, bool comprado) {
    setState(() {
      itens[indexGlobal] = itens[indexGlobal].copyWith(comprado: comprado);
    });
    _salvarDados();
    _mostrarMensagem(comprado ? 'Item comprado!' : 'Item desmarcado!');
  }

  void limparLista() {
    if (itens.isEmpty) return;

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Limpar Lista'),
          content: const Text('Tem certeza que deseja remover todos os itens?'),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
            TextButton(
              onPressed: () {
                final qtd = itens.length;
                setState(() {
                  for (int i = qtd - 1; i >= 0; i--) {
                    final removed = itens.removeAt(i);
                    _listKey.currentState?.removeItem(
                      i,
                      (context, animation) => _buildAnimatedTile(removed, animation),
                      duration: const Duration(milliseconds: 250),
                    );
                  }
                });
                _salvarDados();
                Navigator.of(context).pop();
                _mostrarMensagem('Lista limpa!');
              },
              child: const Text('Limpar', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }

  void mostrarConfirmacaoRemocao(int indexGlobal) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        final item = itens[indexGlobal];
        return AlertDialog(
          title: const Text('Remover Item'),
          content: Text('Remover "${item.titulo}" da lista?'),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                removerItem(indexGlobal);
              },
              child: const Text('Remover', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }

  void _mostrarMensagem(String mensagem) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensagem),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // Compartilhamento
  void compartilharLista() {
    if (itens.isEmpty) {
      _mostrarMensagem('A lista está vazia para compartilhar.');
      return;
    }

    final buffer = StringBuffer();
    buffer.writeln('Minha Lista de Compras');
    buffer.writeln('');
    for (final c in categoriasPadrao) {
      final daCategoria = itens.where((e) => e.categoriaId == c.id).toList();
      if (daCategoria.isEmpty) continue;
      buffer.writeln('• ${c.nome}:');
      for (final it in daCategoria) {
        buffer.writeln('   - ${it.titulo}${it.comprado ? ' (comprado)' : ''}');
      }
      buffer.writeln('');
    }

    Share.share(buffer.toString().trim());
  }

  // UI
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Hero(
          tag: 'titulo-app',
          child: Material(
            color: Colors.transparent,
            child: Text('Minha Lista de Compras'),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.ios_share),
            tooltip: 'Compartilhar',
            onPressed: compartilharLista, // 5) Compartilhamento
          ),
          IconButton(
            icon: const Icon(Icons.clear_all),
            onPressed: limparLista,
            tooltip: 'Limpar lista',
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Input com categoria
            _buildInputArea(),

            // Busca e filtros
            _buildBuscaEFiltros(),

            // Estatísticas
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: itens.isNotEmpty
                  ? Padding(
                      key: const ValueKey('stats'),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _criarEstatistica('Total', '$total', Icons.list, Colors.blue),
                          _criarEstatistica('Comprados', '$comprados', Icons.check_circle, Colors.green),
                          _criarEstatistica('Restantes', '$restantes', Icons.pending, Colors.orange),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(key: ValueKey('no-stats')),
            ),

            // Lista
            Expanded(
              child: carregando
                  ? const Center(child: CircularProgressIndicator())
                  : _buildListaAnimada(),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: adicionarItem,
        icon: const Icon(Icons.add),
        label: const Text('Adicionar'),
      ),
    );
  }

  Widget _buildInputArea() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.15),
            spreadRadius: 1,
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Categoria
          PopupMenuButton<String>(
            tooltip: 'Selecionar categoria',
            initialValue: categoriaSelecionadaId,
            onSelected: (id) => setState(() => categoriaSelecionadaId = id),
            itemBuilder: (context) => [
              for (final c in categoriasPadrao)
                PopupMenuItem<String>(
                  value: c.id,
                  child: Row(
                    children: [
                      Icon(c.icone, color: c.cor),
                      const SizedBox(width: 8),
                      Text(c.nome),
                    ],
                  ),
                ),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade300),
                color: Colors.white,
              ),
              child: Row(
                children: [
                  Icon(getCategoriaById(categoriaSelecionadaId).icone,
                      color: getCategoriaById(categoriaSelecionadaId).cor),
                  const SizedBox(width: 8),
                  Text(getCategoriaById(categoriaSelecionadaId).nome),
                  const Icon(Icons.arrow_drop_down),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Texto
          Expanded(
            child: TextField(
              controller: controladorTexto,
              decoration: const InputDecoration(
                hintText: 'Digite um item...',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.add_shopping_cart),
              ),
              onSubmitted: (_) => adicionarItem(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBuscaEFiltros() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Column(
        children: [
          // Busca
          TextField(
            decoration: const InputDecoration(
              hintText: 'Buscar item...',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
            onChanged: (v) => setState(() => busca = v),
          ),
          const SizedBox(height: 8),
          // Filtros: categoria + status
          Row(
            children: [
              // Filtro categoria
              Expanded(
                child: DropdownButtonFormField<String?>(
                  value: filtroCategoriaId,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    labelText: 'Categoria',
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Todas as categorias'),
                    ),
                    ...categoriasPadrao.map((c) => DropdownMenuItem<String?>(
                          value: c.id,
                          child: Row(
                            children: [
                              Icon(c.icone, color: c.cor),
                              const SizedBox(width: 8),
                              Text(c.nome),
                            ],
                          ),
                        )),
                  ],
                  onChanged: (v) => setState(() => filtroCategoriaId = v),
                ),
              ),
              const SizedBox(width: 8),
              // Filtro status
              Expanded(
                child: DropdownButtonFormField<bool?>(
                  value: filtroComprado,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    labelText: 'Status',
                  ),
                  items: const [
                    DropdownMenuItem<bool?>(
                      value: null,
                      child: Text('Todos'),
                    ),
                    DropdownMenuItem<bool?>(
                      value: false,
                      child: Text('Pendentes'),
                    ),
                    DropdownMenuItem<bool?>(
                      value: true,
                      child: Text('Comprados'),
                    ),
                  ],
                  onChanged: (v) => setState(() => filtroComprado = v),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildListaAnimada() {
    if (itens.isEmpty) {
      return Center(
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 300),
          opacity: 0.8,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.shopping_cart_outlined, size: 64, color: Colors.grey[400]),
              const SizedBox(height: 16),
              const Text(
                'Sua lista está vazia!',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const Text(
                'Adicione itens para começar suas compras',
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    }

    // Observação importante:
    // AnimatedList precisa refletir o "itens" global, então mostramos a lista global
    // e aplicamos o visual de filtro ocultando os que não passam no filtro.
    final indicesVisiveis = <int>[];
    for (int i = 0; i < itens.length; i++) {
      final it = itens[i];
      final match = (busca.isEmpty || it.titulo.toLowerCase().contains(busca.toLowerCase().trim())) &&
          (filtroCategoriaId == null || it.categoriaId == filtroCategoriaId) &&
          (filtroComprado == null || it.comprado == filtroComprado);
      if (match) indicesVisiveis.add(i);
    }

    return AnimatedList(
      key: _listKey,
      initialItemCount: itens.length,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      itemBuilder: (context, index, animation) {
        final item = itens[index];
        final visivel = indicesVisiveis.contains(index);

        return SizeTransition(
          sizeFactor: animation,
          axisAlignment: -1.0,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: visivel
                ? _buildCardItem(item, index)
                : const SizedBox.shrink(key: ValueKey('hidden')),
          ),
        );
      },
    );
  }

  // Item com design aprimorado
  Widget _buildCardItem(ItemCompra item, int indexGlobal) {
    final categoria = getCategoriaById(item.categoriaId);

    return Padding(
      key: ValueKey(item.titulo),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Card(
        child: InkWell(
          onLongPress: () => mostrarConfirmacaoRemocao(indexGlobal),
          child: ListTile(
            leading: Tooltip(
              message: item.comprado ? 'Comprado' : 'Marcar como comprado',
              child: Checkbox(
                value: item.comprado,
                onChanged: (v) => marcarComoComprado(indexGlobal, v ?? false),
              ),
            ),
            title: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                decoration: item.comprado ? TextDecoration.lineThrough : null,
                color: item.comprado ? Colors.grey : Colors.black,
                fontSize: 16,
              ),
              child: Text(item.titulo),
            ),
            subtitle: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: categoria.cor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: categoria.cor.withOpacity(0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(categoria.icone, color: categoria.cor, size: 16),
                      const SizedBox(width: 6),
                      Text(
                        categoria.nome,
                        style: TextStyle(color: categoria.cor, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            trailing: IconButton(
              icon: const Icon(Icons.delete, color: Colors.red),
              onPressed: () => mostrarConfirmacaoRemocao(indexGlobal),
              tooltip: 'Remover',
            ),
            tileColor: item.comprado ? Colors.green[50] : null,
          ),
        ),
      ),
    );
  }

  // Usado nas remoções animadas
  Widget _buildAnimatedTile(ItemCompra item, Animation<double> animation) {
    return SizeTransition(
      sizeFactor: animation,
      axisAlignment: -1.0,
      child: _buildCardItem(item, 0),
    );
  }

  // Widget de estatística
  Widget _criarEstatistica(String titulo, String valor, IconData icone, Color cor) {
    return Column(
      children: [
        Icon(icone, color: cor, size: 24),
        const SizedBox(height: 4),
        Text(
          valor,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: cor),
        ),
        Text(titulo, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }

  @override
  void dispose() {
    controladorTexto.dispose();
    super.dispose();
  }
}