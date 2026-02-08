☁️ AquaOS Cloud - Sistema IoT Inteligente para Aquários

> Versão: 2.0 (Cloud Edition)  

> Conectividade: Firebase Realtime Database  

> Integração: ESP32 (Firmware) + Flutter (Mobile App)



O AquaOS Cloud é a evolução do sistema de automação para aquários, migrando do controle local (Bluetooth) para a nuvem. Isso permite monitoramento e controle total do seu aquário de qualquer lugar do mundo, com histórico detalhado e sincronização em tempo real.



🌟 Novidades da Versão 2.0 (Cloud)

* 🌍 Acesso Remoto Global: Controle luzes, filtros e alimentação via internet (4G/5G/Wi-Fi).
* 🔥 Firebase Realtime: Sincronização instantânea (< 1s) entre o aquário e o aplicativo.
* 📈 Histórico Gráfico: Armazenamento de dados de temperatura na nuvem para análise de longo prazo.
* 📱 Arquitetura Híbrida:
  \* Modo Auto: O ESP32 toma decisões sozinho (mesmo sem internet).

&nbsp;  \* Modo Manual: O usuário assume o controle via App.



🏗️ Arquitetura do Sistema

O projeto é dividido em dois componentes principais:

1\.  Firmware (ESP32): Responsável por ler sensores, acionar relés e comunicar com o Firebase.

2\.  App Mobile (Flutter): Interface do usuário para visualizar dados e enviar comandos.



Estrutura de Pastas

├── firmware/ # Código C++ para o ESP32 (PlatformIO/Arduino) 
├── app/ # Código do Aplicativo Mobile (Flutter)
└── README.md # Esta documentação





🛠️ Tecnologias Utilizadas

* Hardware: ESP32 DevKit V1
* Backend: Google Firebase (Realtime Database \& Authentication)
* Linguagens: C++ (Firmware), Dart (App Mobile)
* Bibliotecas Chave: `Firebase\_ESP\_Client`, `AccelStepper`, `OneWire`.



⚙️ Configuração do Firmware

1\.  Credenciais: \* Crie um arquivo `secrets.h` na pasta do firmware baseado no `secrets.example.h`.

&nbsp;   \* Insira suas chaves de API do Firebase e credenciais Wi-Fi.

&nbsp;   \* \*Nota: O arquivo `secrets.h` não é versionado por segurança.\*



2\.  Mapeamento de Pinos (Pinout):

| Componente | GPIO | Função |

| :--- | :--- | :--- |

| Relé Filtro | 05 | Controle de Filtragem |

| Relé Aquecedor | 17 | Controle de Temperatura |

| Relé Luz | 23 | Iluminação Artificial |

| Coolers | 19 | Resfriamento (PWM) |

| Sensor Temp | 04 | Dados DS18B20 |

| Sensor pH | 34 | Leitura Analógica |



🚀 Como Iniciar

1\.  Clone este repositório.

2\.  Configure o projeto no Console do Firebase e habilite o Realtime Database.

3\.  Carregue o código da pasta `/firmware` no seu ESP32.

4\.  Compile e instale o app da pasta `/app` no seu smartphone.



---

Desenvolvido por: Ana Lívia da Silva Gomes - Gaewnt
Engenharia de Controle e Automação

