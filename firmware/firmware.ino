/*
 * =============================================================
 * PROJETO: AquaOS Cloud v2.0 (Firebase Edition)
 * PLATAFORMA: ESP32 + Firebase Realtime Database
 * =============================================================
 * DESCRIÇÃO:
 * Sistema IoT para gestão de aquários com sincronização em nuvem.
 * Permite controle total via App (Flutter) e registro histórico.
*/

#include <Arduino.h>
#include <WiFi.h>
#include <Firebase_ESP_Client.h>
#include <AccelStepper.h>
#include <OneWire.h>
#include <DallasTemperature.h>
#include "time.h"
#include "addons/TokenHelper.h" // Necessário para geração de token
#include "addons/RTDBHelper.h"  // Facilitadores do RTDB

// Importa credenciais (Crie o arquivo secrets.h)
#if __has_include("secrets.h")
  #include "secrets.h"
#else
  #define WIFI_SSID "SEU_WIFI"
  #define WIFI_PASSWORD "SUA_SENHA"
  #define API_KEY "FIREBASE_API_KEY"
  #define DATABASE_URL "FIREBASE_URL"
#endif

// =============================================================
//               CONFIGURAÇÕES DO SISTEMA
// =============================================================

// --- Horários (Automação) ---
const int TIME_LIGHT_ON  = 10;   // 10:00
const int TIME_LIGHT_OFF = 18;   // 18:00
const int TIME_COOLER_ON = 8;    // 08:00
const int TIME_COOLER_OFF= 20;   // 20:00
const int TIME_FEED_1    = 9;    // 09:00
const int TIME_FEED_2    = 17;   // 17:00

// --- Hardware (Pinout) ---
#define PIN_RELAY_FILTER   5
#define PIN_RELAY_HEATER   17
#define PIN_RELAY_LIGHT    23
#define PIN_COOLER_ULN     19
#define PIN_SENSOR_PH      34
#define PIN_ONE_WIRE       4    // DS18B20

// --- Lógica Relés (Invertido ou Normal) ---
#define LIGADO    LOW  // Módulos relés comuns ativam com LOW
#define DESLIGADO HIGH
#define COOLER_ON HIGH // Transistores geralmente ativam com HIGH
#define COOLER_OFF LOW

// --- Motores de Passo (Alimentador) ---
#define STEPPER_HALFSTEP 8
// Motor 1: IN1-14, IN3-26, IN2-27, IN4-13
AccelStepper stepper1(STEPPER_HALFSTEP, 14, 26, 27, 13);
// Motor 2: IN1-32, IN3-25, IN2-33, IN4-18
AccelStepper stepper2(STEPPER_HALFSTEP, 32, 25, 33, 18);

// --- Sensores ---
OneWire oneWire(PIN_ONE_WIRE);
DallasTemperature sensors(&oneWire);

// --- Firebase ---
FirebaseData fbdo;
FirebaseAuth auth;
FirebaseConfig config;
bool signupOK = false;

// --- Variáveis de Estado ---
bool current_filter_state = true;
bool current_light_state = false;
bool current_heater_state = false;
bool current_cooler_state = false;

// Modos de Operação
bool auto_mode_active = false; // Inicia em Manual por segurança
bool tpa_mode_active = false;

// Comandos Manuais (Vindos do App)
bool manual_cmd_filter = true;
bool manual_cmd_luz = false;
bool manual_cmd_heater = false;
bool manual_cmd_cooler = false;

// Dados do Sistema
int food_counter = 100;
float temp_tank_1 = 0.0;
float temp_tank_2 = 0.0; // Caso tenha segundo sensor
float target_temp = 26.5; 

// Controle de Alimentação Diária
bool fed_today_1 = false;
bool fed_today_2 = false;
int last_day_checked = -1;

// Timers (Multitasking)
unsigned long last_upload = 0;
unsigned long last_download = 0;
unsigned long last_history_upload = 0;
const long UPLOAD_INTERVAL = 3000;      // 3s (Upload Status)
const long DOWNLOAD_INTERVAL = 1000;    // 1s (Leitura de Comandos)
const long HISTORY_INTERVAL = 300000;   // 5min (Histórico Gráfico)

// Fuso Horário (Cuiabá UTC-4)
const long gmtOffset_sec = -14400; 
const int daylightOffset_sec = 0;

// =============================================================
//                     FUNÇÕES AUXILIARES
// =============================================================

struct tm getCurrentTime() {
  struct tm timeinfo;
  if(!getLocalTime(&timeinfo)){ 
    timeinfo.tm_hour = -1; 
  }
  return timeinfo;
}

// Envia Log de Texto para o App
void addLog(String msg) {
  if (Firebase.ready() && signupOK) {
     struct tm now = getCurrentTime();
     char timeStr[10];
     
     if (now.tm_hour != -1) sprintf(timeStr, "[%02d:%02d]", now.tm_hour, now.tm_min);
     else sprintf(timeStr, "[--:--]");
     
     String logText = String(timeStr) + " " + msg;
     // Empilha o log na lista "historico_logs"
     Firebase.RTDB.pushString(&fbdo, "historico_logs", logText);
  }
}

// Ciclo de Alimentação (Mecânico)
void feedFish() {
  Serial.println(">>> ALIMENTANDO <<<");
  addLog("Alimentação Realizada 🐟");
  
  // 1. Shake (Anti-travamento)
  stepper1.moveTo(-1700); stepper2.moveTo(-1700); 
  while (stepper1.distanceToGo() != 0 || stepper2.distanceToGo() != 0) { stepper1.run(); stepper2.run(); }
  delay(500);
  
  // 2. Retorno ao Zero
  stepper1.moveTo(0); stepper2.moveTo(0);
  while (stepper1.distanceToGo() != 0 || stepper2.distanceToGo() != 0) { stepper1.run(); stepper2.run(); }
  
  // 3. Dosagem (Forward)
  stepper1.setCurrentPosition(0); stepper1.moveTo(50);          
  stepper2.setCurrentPosition(0); stepper2.moveTo(50);
  while (stepper1.distanceToGo() != 0 || stepper2.distanceToGo() != 0) { stepper1.run(); stepper2.run(); }
  
  // 4. Desliga Bobinas (Economia de Energia)
  digitalWrite(14, LOW); digitalWrite(26, LOW); digitalWrite(27, LOW); digitalWrite(13, LOW);
  digitalWrite(32, LOW); digitalWrite(25, LOW); digitalWrite(33, LOW); digitalWrite(18, LOW);
  stepper1.setCurrentPosition(0); stepper2.setCurrentPosition(0);
  
  // Atualiza Contador
  food_counter--;
  if(food_counter < 0) food_counter = 0;
  
  // Feedback para a Nuvem
  if(signupOK) {
    if(!auto_mode_active) Firebase.RTDB.setBool(&fbdo, "botoes/alimentar_manual", false); 
    Firebase.RTDB.setInt(&fbdo, "status/racao", food_counter);
  }
}

// Lógica Principal (Cérebro do Sistema)
void runSystemLogic() {
  struct tm now = getCurrentTime();
  
  // Leitura de Sensores
  sensors.requestTemperatures();
  float t1 = sensors.getTempCByIndex(0);
  
  // Filtro de Ruído do Sensor (Ignora -127 ou 85 que são erros comuns do DS18B20)
  if (t1 > -40 && t1 < 85 && t1 != DEVICE_DISCONNECTED_C) {
      temp_tank_1 = t1;
  }
  
  // --- HIERARQUIA DE CONTROLE ---
  
  // 1. Prioridade Máxima: MODO TPA (Segurança)
  if (tpa_mode_active) {
    current_filter_state = false;
    current_light_state = false;
    current_heater_state = false;
    current_cooler_state = false;
  } 
  // 2. Prioridade Média: MODO AUTOMÁTICO (Inteligente)
  else if (auto_mode_active) {
    current_filter_state = true; // Filtro sempre ligado no auto

    // Timer Luz e Cooler
    if (now.tm_hour != -1) {
        current_light_state = (now.tm_hour >= TIME_LIGHT_ON && now.tm_hour < TIME_LIGHT_OFF);
        current_cooler_state = (now.tm_hour >= TIME_COOLER_ON && now.tm_hour < TIME_COOLER_OFF);
    }

    // Termostato Simples
    if (temp_tank_1 < target_temp - 0.5) { 
       current_heater_state = true;
    } else if (temp_tank_1 > target_temp) {
       current_heater_state = false;
    }

    // Agendamento de Alimentação
    if (now.tm_hour != -1) {
        // Reseta flags se mudou o dia
        if (now.tm_mday != last_day_checked) {
            fed_today_1 = false; fed_today_2 = false;
            last_day_checked = now.tm_mday;
        }
        // Checa horários
        if (now.tm_hour == TIME_FEED_1 && !fed_today_1) { feedFish(); fed_today_1 = true; }
        if (now.tm_hour == TIME_FEED_2 && !fed_today_2) { feedFish(); fed_today_2 = true; }
    }
  } 
  // 3. Prioridade Baixa: MODO MANUAL (Controle via App)
  else {
    current_filter_state = manual_cmd_filter;
    current_light_state = manual_cmd_luz;
    current_heater_state = manual_cmd_heater;
    current_cooler_state = manual_cmd_cooler;
  }

  // --- APLICAÇÃO FÍSICA NOS PINOS ---
  digitalWrite(PIN_RELAY_FILTER, current_filter_state ? LIGADO : DESLIGADO);
  digitalWrite(PIN_RELAY_LIGHT, current_light_state ? LIGADO : DESLIGADO);
  digitalWrite(PIN_RELAY_HEATER, current_heater_state ? LIGADO : DESLIGADO);
  digitalWrite(PIN_COOLER_ULN, current_cooler_state ? COOLER_ON : COOLER_OFF);
}

// Sincronia: ESP32 -> Firebase (Status)
void syncFirebaseUpload() {
  if (Firebase.ready() && signupOK) {
    // Usamos setJSON para enviar tudo num pacote só (economiza banda)
    FirebaseJson json;
    json.set("temperatura", temp_tank_1);
    json.set("racao", food_counter);
    json.set("filtro_on", current_filter_state);
    json.set("luz_on", current_light_state);
    json.set("heater_on", current_heater_state);
    json.set("cooler_on", current_cooler_state);
    
    Firebase.RTDB.updateNode(&fbdo, "status", &json);
  }
}

// Sincronia: Firebase -> ESP32 (Comandos)
void syncFirebaseDownload() {
  if (Firebase.ready() && signupOK) {
    // É mais eficiente ler o nó pai "botoes" e "modos" de uma vez
    // Mas para manter simples e legível, vamos ler individualmente ou por grupos
    
    // 1. Modos de Operação
    if (Firebase.RTDB.getBool(&fbdo, "modos/auto_mode")) auto_mode_active = fbdo.boolData();
    if (Firebase.RTDB.getBool(&fbdo, "modos/tpa_mode")) tpa_mode_active = fbdo.boolData();
    
    // 2. Comandos Manuais (Lê sempre, mas só usa se estiver em Manual)
    if (Firebase.RTDB.getBool(&fbdo, "botoes/filtro_manual")) manual_cmd_filter = fbdo.boolData();
    if (Firebase.RTDB.getBool(&fbdo, "botoes/luz_manual")) manual_cmd_luz = fbdo.boolData();
    if (Firebase.RTDB.getBool(&fbdo, "botoes/heater_manual")) manual_cmd_heater = fbdo.boolData();
    if (Firebase.RTDB.getBool(&fbdo, "botoes/cooler_manual")) manual_cmd_cooler = fbdo.boolData();

    // 3. Gatilho de Alimentação Manual (Independente do modo, se o usuário forçar)
    if (!auto_mode_active && !tpa_mode_active) { 
        if (Firebase.RTDB.getBool(&fbdo, "botoes/alimentar_manual")) {
          if (fbdo.boolData() == true) feedFish();
        }
    }
  }
}

// Histórico Gráfico (A cada 5 min)
void uploadHistoryData() {
  if (Firebase.ready() && signupOK && temp_tank_1 > 0) {
    struct tm now = getCurrentTime();
    if(now.tm_hour != -1) {
        // Cria um timestamp UNIX para facilitar gráficos no Flutter
        String timestampNode = String(mktime(&now));
        String path = "historico/temperatura/" + timestampNode;
        
        FirebaseJson json;
        json.set("val", temp_tank_1); 
        json.set("date", String(now.tm_mday) + "/" + String(now.tm_mon + 1));
        json.set("hour", String(now.tm_hour) + ":" + String(now.tm_min));
        
        Firebase.RTDB.setJSON(&fbdo, path.c_str(), &json);
    }
  }
}

void setup() {
  Serial.begin(115200);

  // Configuração Pinos
  pinMode(PIN_RELAY_FILTER, OUTPUT); pinMode(PIN_RELAY_HEATER, OUTPUT);
  pinMode(PIN_RELAY_LIGHT, OUTPUT); pinMode(PIN_COOLER_ULN, OUTPUT);
  pinMode(PIN_SENSOR_PH, INPUT);
  
  // Estado Inicial Seguro
  digitalWrite(PIN_RELAY_FILTER, DESLIGADO); 
  digitalWrite(PIN_RELAY_LIGHT, DESLIGADO);
  digitalWrite(PIN_RELAY_HEATER, DESLIGADO); 
  digitalWrite(PIN_COOLER_ULN, COOLER_OFF);
  
  // Configuração Motores
  stepper1.setMaxSpeed(1000.0); stepper1.setAcceleration(500.0);
  stepper2.setMaxSpeed(1000.0); stepper2.setAcceleration(500.0);
  
  // Conexão Wi-Fi
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  Serial.print("Conectando Wi-Fi");
  while (WiFi.status() != WL_CONNECTED) { delay(500); Serial.print("."); }
  Serial.println("\nWi-Fi Conectado!");

  // Configuração Hora (NTP)
  configTime(gmtOffset_sec, daylightOffset_sec, "pool.ntp.org");

  // Configuração Firebase
  config.api_key = API_KEY;
  config.database_url = DATABASE_URL;
  
  // Se estiver usando Auth Anônimo ou Email/Senha:
  // auth.user.email = "seu_email"; auth.user.password = "sua_senha";
  
  if (Firebase.signUp(&config, &auth, "", "")) {
    signupOK = true;
    Serial.println("Firebase Conectado!");
  } else {
    Serial.printf("%s\n", config.signer.signupError.message.c_str());
  }
  
  Firebase.begin(&config, &auth);
  Firebase.reconnectWiFi(true);
}

void loop() {
  // Lógica do Sistema (Roda sempre)
  runSystemLogic();
  
  unsigned long now = millis();

  // Tarefas Agendadas (Multitasking não-bloqueante)
  if (now - last_download > DOWNLOAD_INTERVAL) { 
    last_download = now; 
    syncFirebaseDownload(); 
  }
  
  if (now - last_upload > UPLOAD_INTERVAL) { 
    last_upload = now; 
    syncFirebaseUpload(); 
  }
  
  if (now - last_history_upload > HISTORY_INTERVAL) { 
    last_history_upload = now; 
    uploadHistoryData(); 
  }
}