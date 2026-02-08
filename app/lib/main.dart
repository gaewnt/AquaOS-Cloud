import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/services.dart';

// Se você gerou o arquivo de opções com o flutterfire configure, descomente a linha abaixo:
// import 'firebase_options.dart';

// ============================================================================
// ⚙️ ÁREA DE CONFIGURAÇÃO DO USUÁRIO (PREENCHA AQUI)
// ============================================================================
class AppConfig {
  // 1. Nome do App na Barra Superior
  static const String appTitle = 'AquaOS Cloud ☁️';

  // 2. Caminhos do Banco de Dados (Firebase Realtime Database)
  // Certifique-se que estes caminhos batem com o que está no código do ESP32
  static const String pathTemp1 = 'status/temperatura';
  static const String pathTemp2 = 'status/temperatura2';
  static const String pathRacao = 'status/racao';

  static const String pathHeaterStatus = 'status/heater_on';
  static const String pathCoolerStatus = 'status/cooler_on';

  static const String pathAutoMode = 'modos/auto_mode';
  static const String pathTpaMode = 'modos/tpa_mode';

  // Botões Manuais
  static const String btnLuz = 'botoes/luz_manual';
  static const String btnFiltro = 'botoes/filtro_manual';
  static const String btnCooler = 'botoes/cooler_manual';
  static const String btnHeater = 'botoes/heater_manual';
  static const String btnFeed = 'botoes/alimentar_manual';

  // Histórico
  static const String pathLogs = 'historico_logs';
}
// ============================================================================

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    // INICIALIZAÇÃO DO FIREBASE
    // Se você usa google-services.json (Android) e GoogleService-Info.plist (iOS),
    // deixe como está.
    // Se você gerou o arquivo firebase_options.dart, mude para:
    // await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint("⚠️ ERRO AO INICIAR FIREBASE: $e");
    debugPrint(
      "Verifique se o arquivo google-services.json está na pasta android/app/",
    );
  }

  runApp(const AquaOSApp());
}

class AquaOSApp extends StatefulWidget {
  const AquaOSApp({super.key});

  @override
  State<AquaOSApp> createState() => _AquaOSAppState();
}

class _AquaOSAppState extends State<AquaOSApp> {
  ThemeMode _themeMode = ThemeMode.system; // Inicia seguindo o sistema

  void toggleTheme() {
    setState(() {
      _themeMode = _themeMode == ThemeMode.light
          ? ThemeMode.dark
          : ThemeMode.light;
    });
  }

  @override
  Widget build(BuildContext context) {
    // --- DEFINIÇÃO DO TEMA CLARO ---
    final ThemeData lightTheme = ThemeData(
      brightness: Brightness.light,
      primarySwatch: Colors.blue,
      scaffoldBackgroundColor: const Color(0xFFF0F4F8),
      useMaterial3: true,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.blue[800],
        foregroundColor: Colors.white,
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
      cardTheme: CardTheme(
        color: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );

    // --- DEFINIÇÃO DO TEMA ESCURO ---
    final ThemeData darkTheme = ThemeData(
      brightness: Brightness.dark,
      primarySwatch: Colors.teal,
      scaffoldBackgroundColor: const Color(0xFF121212),
      useMaterial3: true,
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF1F1F1F),
        foregroundColor: Colors.white,
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
      cardTheme: CardTheme(
        color: const Color(0xFF2C2C2C),
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      iconTheme: const IconThemeData(color: Colors.tealAccent),
    );

    return MaterialApp(
      title: 'AquaOS Client',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: _themeMode,
      home: DashboardPage(
        onThemeToggle: toggleTheme,
        isDarkMode: _themeMode == ThemeMode.dark,
      ),
    );
  }
}

class DashboardPage extends StatefulWidget {
  final VoidCallback onThemeToggle;
  final bool isDarkMode;

  const DashboardPage({
    super.key,
    required this.onThemeToggle,
    required this.isDarkMode,
  });

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final DatabaseReference _dbRef = FirebaseDatabase.instance.ref();

  @override
  Widget build(BuildContext context) {
    final sectionTitleColor = widget.isDarkMode
        ? Colors.tealAccent
        : Colors.black87;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          AppConfig.appTitle,
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        elevation: 0,
        actions: [
          IconButton(
            onPressed: widget.onThemeToggle,
            icon: Icon(widget.isDarkMode ? Icons.light_mode : Icons.dark_mode),
            tooltip: "Alternar Tema",
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- SEÇÃO 1: MONITORAMENTO ---
            _buildSectionTitle("Monitoramento", sectionTitleColor),
            const SizedBox(height: 15),
            Row(
              children: [
                _buildSensorCard(
                  'Aquário Principal',
                  AppConfig.pathTemp1,
                  '°C',
                  Icons.thermostat,
                  Colors.orange,
                ),
                const SizedBox(width: 15),
                _buildSensorCard(
                  'Tanque Reserva',
                  AppConfig.pathTemp2,
                  '°C',
                  Icons.thermostat,
                  Colors.deepOrangeAccent,
                ),
              ],
            ),
            const SizedBox(height: 15),
            Row(
              children: [
                _buildSensorCard(
                  'Nível Ração',
                  AppConfig.pathRacao,
                  '%',
                  Icons.set_meal,
                  Colors.green,
                ),
                const SizedBox(width: 15),
                Expanded(child: _buildRealStatusCard()),
              ],
            ),

            const SizedBox(height: 30),

            // --- SEÇÃO 2: MODOS AUTOMÁTICOS ---
            _buildSectionTitle("Modos de Operação", sectionTitleColor),
            const SizedBox(height: 15),
            _buildSwitchCard(
              'Modo Automático (IA)',
              AppConfig.pathAutoMode,
              Icons.auto_awesome,
              Colors.teal,
              isPriority: true,
            ),
            _buildSwitchCard(
              'Modo TPA (Manutenção)',
              AppConfig.pathTpaMode,
              Icons.build_circle,
              Colors.redAccent,
              isPriority: true,
            ),

            const SizedBox(height: 30),

            // --- SEÇÃO 3: CONTROLE MANUAL ---
            _buildSectionTitle("Controles Manuais", sectionTitleColor),
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Text(
                "⚠️ Ativos apenas se o Modo Automático estiver DESLIGADO.",
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ),

            // Grid de Botões para economizar espaço
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 2.5,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              children: [
                _buildSwitchCard(
                  'Luzes',
                  AppConfig.btnLuz,
                  Icons.lightbulb,
                  Colors.amber,
                ),
                _buildSwitchCard(
                  'Filtro',
                  AppConfig.btnFiltro,
                  Icons.water_drop,
                  Colors.blue,
                ),
                _buildSwitchCard(
                  'Coolers',
                  AppConfig.btnCooler,
                  Icons.ac_unit,
                  Colors.cyan,
                ),
                _buildSwitchCard(
                  'Aquecedor',
                  AppConfig.btnHeater,
                  Icons.local_fire_department,
                  Colors.orange,
                ),
              ],
            ),

            const SizedBox(height: 20),

            // --- BOTÃO DE AÇÃO RÁPIDA (ALIMENTAR) ---
            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton.icon(
                onPressed: () {
                  _dbRef.child(AppConfig.btnFeed).set(true);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        '📡 Enviando comando: Alimentar Peixes! 🐟',
                      ),
                      duration: Duration(seconds: 2),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                },
                icon: const Icon(Icons.restaurant),
                label: const Text(
                  "ALIMENTAR AGORA",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: widget.isDarkMode
                      ? Colors.teal[700]
                      : Colors.blue[700],
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 4,
                ),
              ),
            ),

            const SizedBox(height: 30),

            // --- SEÇÃO 4: LOGS ---
            _buildSectionTitle("Histórico de Eventos", sectionTitleColor),
            const SizedBox(height: 10),
            _buildLogTerminal(),
            const SizedBox(height: 50),
          ],
        ),
      ),
    );
  }

  // --- WIDGETS AUXILIARES ---

  Widget _buildSectionTitle(String title, Color color) {
    return Text(
      title,
      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color),
    );
  }

  Widget _buildSensorCard(
    String title,
    String path,
    String unit,
    IconData icon,
    Color lightColor,
  ) {
    Color finalIconColor = widget.isDarkMode
        ? lightColor.withOpacity(0.8)
        : lightColor;
    Color textColor = widget.isDarkMode ? Colors.white : Colors.black87;

    return Expanded(
      child: StreamBuilder(
        stream: _dbRef.child(path).onValue,
        builder: (context, snapshot) {
          String value = "--";
          if (snapshot.hasData && snapshot.data!.snapshot.value != null) {
            value = snapshot.data!.snapshot.value.toString();
            // Validação simples para evitar exibir "0.0" ou "-127" se sensor falhar
            double? numVal = double.tryParse(value);
            if (numVal != null && (numVal < -50 || numVal > 100)) {
              value = "Err";
              finalIconColor = Colors.red;
            }
          }
          return Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
              child: Column(
                children: [
                  Icon(icon, size: 30, color: finalIconColor),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    style: const TextStyle(fontSize: 12),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "$value$unit",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildRealStatusCard() {
    Color textColor = widget.isDarkMode ? Colors.white : Colors.black87;

    return StreamBuilder(
      stream: _dbRef.child(AppConfig.pathHeaterStatus).onValue,
      builder: (context, snapshotHeater) {
        return StreamBuilder(
          stream: _dbRef.child(AppConfig.pathCoolerStatus).onValue,
          builder: (context, snapshotCooler) {
            String status = "Estável";
            IconData icon = Icons.check_circle_outline;
            Color color = Colors.grey;

            bool heaterOn =
                snapshotHeater.hasData &&
                snapshotHeater.data!.snapshot.value == true;
            bool coolerOn =
                snapshotCooler.hasData &&
                snapshotCooler.data!.snapshot.value == true;

            if (heaterOn) {
              status = "Aquecendo";
              icon = Icons.local_fire_department;
              color = Colors.orange;
            } else if (coolerOn) {
              status = "Resfriando";
              icon = Icons.ac_unit;
              color = Colors.cyan;
            }

            return Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 16,
                  horizontal: 8,
                ),
                child: Column(
                  children: [
                    Icon(icon, size: 30, color: color),
                    const SizedBox(height: 8),
                    const Text(
                      "Status Térmico",
                      style: TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      status,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSwitchCard(
    String title,
    String path,
    IconData icon,
    Color activeColor, {
    bool isPriority = false,
  }) {
    return StreamBuilder(
      stream: _dbRef.child(path).onValue,
      builder: (context, snapshot) {
        bool isActive = false;
        if (snapshot.hasData && snapshot.data!.snapshot.value != null) {
          isActive = snapshot.data!.snapshot.value == true;
        }

        Color iconBgColor = widget.isDarkMode
            ? Colors.grey[800]!
            : Colors.grey[100]!;
        Color finalActiveColor = activeColor;
        if (isPriority && widget.isDarkMode)
          finalActiveColor = activeColor.withOpacity(0.8);

        return Card(
          margin: const EdgeInsets.only(
            bottom: 8,
          ), // Reduzi a margem para caber melhor
          shape: isPriority && isActive
              ? RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: finalActiveColor, width: 2),
                )
              : null,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 0,
            ),
            dense: true, // Deixa o item mais compacto
            leading: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: isActive
                    ? finalActiveColor.withOpacity(0.2)
                    : iconBgColor,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: isActive ? finalActiveColor : Colors.grey,
                size: 20,
              ),
            ),
            title: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
            trailing: Transform.scale(
              scale: 0.8, // Switch um pouco menor
              child: Switch(
                value: isActive,
                activeTrackColor: finalActiveColor,
                activeColor: Colors.white,
                inactiveThumbColor: Colors.grey[400],
                onChanged: (val) {
                  // Lógica de exclusão mútua (Auto vs TPA)
                  if (path == AppConfig.pathTpaMode && val == true) {
                    _dbRef.child(AppConfig.pathAutoMode).set(false);
                  }
                  if (path == AppConfig.pathAutoMode && val == true) {
                    _dbRef.child(AppConfig.pathTpaMode).set(false);
                  }
                  _dbRef.child(path).set(val);
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildLogTerminal() {
    return Container(
      height: 150,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: widget.isDarkMode
            ? const Color(0xFF1E1E1E)
            : const Color(0xFFFAFAFA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.withOpacity(0.3)),
      ),
      child: StreamBuilder(
        stream: _dbRef.child(AppConfig.pathLogs).limitToLast(15).onValue,
        builder: (context, snapshot) {
          if (!snapshot.hasData || snapshot.data!.snapshot.value == null) {
            return const Center(
              child: Text(
                "Aguardando registros...",
                style: TextStyle(color: Colors.grey),
              ),
            );
          }

          final data = snapshot.data!.snapshot.value;
          List<String> logs = [];

          if (data is Map) {
            data.forEach((key, value) => logs.add(value.toString()));
            // Maps do Firebase não garantem ordem, então ordenamos por chave se for timestamp,
            // ou apenas exibimos. Idealmente use List no push() do Firebase.
            logs.sort();
          } else if (data is List) {
            for (var item in data) {
              if (item != null) logs.add(item.toString());
            }
          }

          logs = logs.reversed.toList(); // Mais recentes no topo

          return ListView.builder(
            itemCount: logs.length,
            itemBuilder: (context, index) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "➤ ",
                      style: TextStyle(color: Colors.grey[600], fontSize: 10),
                    ),
                    Expanded(
                      child: Text(
                        logs[index],
                        style: TextStyle(
                          fontFamily:
                              'Courier', // Fonte monoespaçada estilo terminal
                          fontSize: 12,
                          color: widget.isDarkMode
                              ? Colors.greenAccent[100]
                              : Colors.blueGrey[800],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
