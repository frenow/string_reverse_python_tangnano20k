# Projeto Reverse UART - Tang Nano 20K

## Visão Geral

Sistema de comunicação unidirecional entre PC e FPGA que envia uma string e recebe a string invertida.

## Arquitetura do Sistema

```
+---------------+       UART       +------------------+      +------------------+
|  reverse.py   | <============> |  uart_reverse    | <--> |    uart_rx       |
|   (Python)    |    RS-232      |    (FPGA)       |      |    (Receptor)   |
+---------------+                +------------------+      +------------------+
                                          |                          |
                                     +----+----+                     |
                                     |         |                   |
                                     |      uart_tx               |
                                     |    (Transmissor)           |
                                     +-----------------------------+
                                                      |
                                              +------------------+
                                              |    UART Output   |
                                              +------------------+
```

## Hardware

| Parâmetro | Valor |
|----------|-------|
|Placa|Tang Nano 20K (Gowin)|
|Clock|27 MHz|
|Baud Rate|115200 bps|
|Portas|COM9 (Python), GPIO (FPGA)|

---

# Programa Python (reverse.py)

## Descrição

Cliente UART que envia uma string e recebe a string invertida.

## Código Fonte

```python
import sys
import time
import serial

SERIAL_PORT = 'COM9'
SERIAL_BAUD = 115200
ser = serial.Serial(SERIAL_PORT, SERIAL_BAUD, timeout=1)

def current_time():
    return time.strftime("%H:%M:%S", time.localtime())

def send_to_fpga(pmsg):
    msg = f"{pmsg}\n"
    ser.write(msg.encode('utf-8'))
    ser.flush()
    print(f'{current_time()} : Sent to FPGA: {msg.strip()}')

def read_from_fpga():
    line = ser.readline().decode('utf-8').strip()
    return line

message = 'Emerson\n'

try:
    print(f'{current_time()} : Reverse system from fpga tangnano 20k')
    send_to_fpga(message)
    result = read_from_fpga()
    print(result)
except Exception as e:
    print(f'{current_time()} : Error occurred: {e}, retrying in 5s.')
    time.sleep(5)
```

## Análise do Código

### Configuração Serial

|Linha|Descrição|
|-----|---------|
|6|Port COM9 (alterar para /dev/ttyUSB0 no Linux)|
|7|115200 baud|
|8|Timeout de 1 segundo|

### Funções Principais

| Função | Descrição | Entrada | Saída |
|-------|----------|--------|-------|
| `send_to_fpga()` | Envia string com newline | string | UART |
| `read_from_fpga()` | Recebe resposta | UART | string |
| `current_time()` | Retorna hora atual | - | HH:MM:SS |

### Fluxo de Execução

```
1. Abre porta serial (COM9, 115200 baud)
2. Envia "Emerson\n" 
3. FPGA processa e retorna string invertida
4. Recebe "nosnreE\n"
5. print() exibe resultado
```

### Mensagem Enviada/Recebida

| Tipo | Mensagem |
|------|---------|
| Enviada | `"Emerson\n"` |
| Recebida | `"nosnreE"` |

---

# Firmware FPGA (uart_reverse.v)

## Descrição

Módulo top que coordena a recepção via UART, inversão da string e transmissão de retorno.

## Parâmetros

```verilog
parameter CLK_FRE      = 27;      // Clock em MHz
parameter UART_FRE     = 115200;  // Baud rate
parameter BUFFER_SIZE  = 256;     // Tamanho máximo do buffer
```

## Máquina de Estados

| Estado | Descrição | Transição |
|--------|----------|----------|
| IDLE | Estado inicial, limpa contadores | → RECEIVE |
| RECEIVE | Recebe bytes até \n | \n → SEND |
| SEND | Envia string invertida | Finish → IDLE |

## Registadores

| Registrador | Tamanho | Descrição |
|-----------|--------|---------|
| rx_buf | 256 × 8 | Buffer de recepção |
| rx_cnt | 8 | Contador de bytes recebidos |
| tx_cnt | 8 | Contador de bytes enviados |
| tx_data | 8 | Dado a ser transmitido |
| tx_data_valid | 1 | Flag de dado válido |
| state | 3 | Estado atual da FSM |

## Interface Externa

```
module uart_reverse(
    input      clk,        // 27 MHz clock
    input      rst,        // Reset (ativo baixo)
    input      uart_rx,   // RX pin
    output     uart_tx    // TX pin
);
```

## Lógica de Inversão

```verilog
// Linha 69: Inversão index
tx_data <= rx_buf[rx_cnt - 1 - tx_cnt];
```

Para "Emerson" (7 bytes):
- rx_cnt = 7
- tx_cnt = 0 → rx_buf[6] = 'n' → primeiro
- tx_cnt = 1 → rx_buf[5] = 'o'
- tx_cnt = 2 → rx_buf[4] = 's'
- tx_cnt = 3 → rx_buf[3] = 'n'
- tx_cnt = 4 → rx_buf[2] = 'r'
- tx_cnt = 5 → rx_buf[1] = 'e'
- tx_cnt = 6 → rx_buf[0] = 'E' → último

---

# Módulos UART (uart_rx.v e uart_tx.v)

## uart_rx.v - Receptor

### Esquema de Estados

```
S_IDLE → S_START → S_REC_BYTE → S_STOP → S_DATA → S_IDLE
  │        │         │         │        │
  │   Detecta borda    Recebe 8    Aguarda    Transfere
  │   de descida      bits (LSB   bit stop   dados
```

### Detecção de Borda

```verilog
// Linha 32: Detecção de borda de descida
assign rx_negedge = rx_d1 && ~rx_d0;
```

Dois registradores em cascata para filtrar ruído:
- rx_d0 = rx_pin (atraso de 1 clock)
- rx_d1 = rx_d0 (atraso de 2 clocks)
- Borda de descida: rx_d1=1 AND rx_d0=0

### Amostragem

```verilog
// Linha 138: Amostragem no meio do bit
cycle_cnt == CYCLE/2 - 1
```

CYCLE = 27_000_000 / 115200 ≈ 234 ciclos por bit

Amostragem no meio do bit (117 ciclos) para máxima margem de robustez.

### Registradores Internos

| Registrador | Tamanho | Descrição |
|------------|--------|----------|
| rx_bits | 8 | Buffer temporário |
| cycle_cnt | 16 | Contador de ciclos |
| bit_cnt | 3 | Contador de bits (0-7) |
| rx_d0, rx_d1 | 1 | Filtro de borda |

## uart_tx.v - Transmissor

### Esquema de Estados

```
S_IDLE → S_START → S_SEND_BYTE → S_STOP → S_IDLE
  │        │          │           │
  │    Start bit   8 data bits   Stop bit
  │     (0)         (LSB first)   (1)
```

### Protocolo UART

| Configuração | Valor |
|-------------|-------|
| Bits de dados| 8 |
| Bits de stop | 1 |
| Paridade | Nenhuma |
| Bit de start | 0 |
| Order | LSB first |

### Temporização

```verilog
// Linha 15: Ciclos por bit
localparam CYCLE = CLK_FRE * 1000000 / BAUD_RATE;
```

Para 27 MHz e 115200 baud: CYCLE = 234 ciclos

### Registradores Internos

| Registrador | Tamanho | Descrição |
|-------------|--------|----------|
| tx_data_latch | 8 | Dado congelado para envio |
| cycle_cnt | 16 | Contador de ciclos |
| bit_cnt | 3 | Contador de bits (0-7) |
| tx_reg | 1 | Registrador de saída |

### Handshake com Módulo Pai

```verilog
// Linha 40: Transição para envio
if(tx_data_valid == 1'b1)
    next_state <= S_START;

// Linha 73-75: Pronto para próximo byte
else if(state == S_STOP && cycle_cnt == CYCLE - 1)
    tx_data_ready <= 1'b1;
```

O transmissor sinaliza `tx_data_ready` quando está pronto para receber novo dado.

---

# Fluxo Completo de Dados

## Timeline

```
Tempo    Python              UART              FPGA (uart_rx)
  │        │                  │                    │
  │   "Emerson\n"            │                    │
  │─────────────>   │        │                    │
  │                ├���─��────>│ rx_data_valid=1     │
  │                │        │ rx_data='E'        │
  │                │        │ rx_buf[0]='E'       │
  │                │        │ ...                │
  │                │        │ rx_buf[6]='n'      │
  │                │        │ rx_data='\n'        │
  │                │        │ rx_cnt=7           │
  │                │        │ rx_cnt-1-tx_cnt   │
  │                │        │        =6           │
  │                │        │                ┌────┤
  │                │        │                │   │
  │                │        │                │ TX│
  │                │        │              │─┘   │
  │                │        │ tx_data='n'     │    │
  │                │<──────│ tx_pin='n'     │    │
  │                │       │                 │    │
  │         'n' ◄──┤      │                 │    │
  │                │       │ tx_cnt=1         │    │
  │                │<──────│ tx_data='o'      │    │
  │                │       │                 │    │
  │         'o' ◄──┤      │                 │    │
  │                │       │ tx_cnt=2         │    │
  │                │       │ ...              │    │
  │                │       │                 │    │
  │        'E' ◄───┤      │                 │    │
  │                │       │ tx_cnt=6         │    │
  │                │       │ tx_cnt=7 → IDLE  │    │
  │                │       │                 │    │
print("nosnreE")
```

## Exemplo com "Emerson"

| Etapa | rx_buf | tx_cnt | Caractere Enviado |
|------|-------|--------|-----------------|
| Recebe | [0]='E'[1]='m'[2]='o'[3]='r'[4]='s'[5]='o'[6]='n' | - | - |
| Envio 1 | - | 0 | rx_buf[6]='n' |
| Envio 2 | - | 1 | rx_buf[5]='o' |
| Envio 3 | - | 2 | rx_buf[4]='s' |
| Envio 4 | - | 3 | rx_buf[3]='r' |
| Envio 5 | - | 4 | rx_buf[2]='o' |
| Envio 6 | - | 5 | rx_buf[1]='m' |
| Envio 7 | - | 6 | rx_buf[0]='E' |

---

# Instalação e Uso

## Python

```bash
# Executar
python reverse.py

# Alterar porta serial se necessário
# Windows: COM9, COM10, etc.
# Linux: /dev/ttyUSB0, /dev/ttyUSB1, etc.
SERIAL_PORT = 'COM9'
```

## FPGA

1. Criar projeto no Gowin EDA
2. Adicionar arquivos:
   - uart_reverse.v
   - uart_tx.v
   - uart_rx.v
3. Definir pinos:
   - clk: Pino do clock (27 MHz)
   - rst: Pino de reset (ativo baixo)
   - uart_rx: Pino GPIO de entrada
   - uart_tx: Pino GPIO de saída
4. Compilar e programar

---

# Histórico de Correções

| Versão | Problema | Solução |
|--------|----------|--------|
| 1.0 | String limitada a 16 bytes | Buffer aumentado para 256 bytes |
| 2.0 | Último caractere cortado | Corrigida lógica de comparação |
| 3.0 | Execuções subsequentes falhavam | Simplificada FSM, removidos flags |
| 4.0 | String não retornava | Reescrita lógica de handshake |
| 5.0 | Estável | Versão final simplificada |

---

# Limitações e Considerações

1. **Delimiter**: Usa `\n` (0x0A) como final de string
2. **Buffer**: Máximo de 256 bytes
3. **Encoding**: UTF-8
4. **Flow Control**: Nenhum
5. **Reset**: Alto ativo (ativo baixo no FPGA)