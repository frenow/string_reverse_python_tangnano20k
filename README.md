# Projeto Reverse UART - Tang Nano 20K

## Visão Geral

Projeto que comunica com FPGA Tang Nano 20K via UART, envia uma string e recebe a string invertida.

## Arquitetura

```
+---------------+       UART       +------------------+
|  reverse.py   | <============> |  uart_reverse.v  |
|   (Python)    |    RS-232      |    (FPGA)       |
+---------------+                +------------------+
                                               |
                                          +----+----+
                                          |         |
                                     uart_rx   uart_tx
```

## Hardware

- **Placa**: Tang Nano 20K ( Gowin )
- **Clock**: 27 MHz
- **Baud Rate**: 115200
- **Porta**: COM9 (configurável)

## Software (Python)

### reverse.py

| Função | Descrição |
|--------|----------|
| `send_to_fpga()` | Envia mensagem com `\n` como delimitador |
| `read_from_fpga()` | Recebe resposta via `readline()` |

**Mensagem enviada**: `"Emerson Duarte\n"`

**Fluxo**:
1. Abre porta serial COM9 (115200 baud, 1s timeout)
2. Envia string com newline
3. Aguarda resposta
4. Imprime resultado

## Firmware (Verilog)

### uart_reverse.v

Módulo principal que processa a string invertida.

#### Parâmetros

```verilog
CLK_FRE = 27 MHz
UART_FRE = 115200 bps
MAX_CHARS = 16
```

#### Máquina de Estados

| Estado | Descrição |
|--------|-----------|
| IDLE | Espera para receber |
| RECEIVE | Armazena caracteres no buffer |
| SEND | Envia string invertida |

#### Buffer de Recepção

```verilog
reg[7:0] rx_buf[0:15];  // 16 bytes
reg[7:0] rx_cnt;         // contador
```

#### Lógica de Inversão

```verilog
tx_data <= rx_buf[rx_cnt - 1 - tx_cnt];
```

Para "Emerson Duarte" (14 caracteres):
- rx_buf[0] = 'E'
- rx_buf[1] = 'm'
- ...
- rx_buf[13] = 'e'

Invertido: rx_buf[13] → rx_buf[0] = "eadruaD nsmreE"

### uart_rx.v

Módulo de recepção UART.

| Estado | Descrição |
|--------|-----------|
| S_IDLE | Espera borda de descida |
| S_START | Detecta bit start |
| S_REC_BYTE | Recebe 8 bits |
| S_STOP | Recebe bit stop |
| S_DATA | Transfere para saída |

Amostragem: meio do bit (`CYCLE/2`)

### uart_tx.v

Módulo de transmissão UART.

| Estado | Descrição |
|--------|-----------|
| S_IDLE | Espera dado válido |
| S_START | Envia bit start (0) |
| S_SEND_BYTE | Envia 8 bits |
| S_STOP | Envia bit stop (1) |

Ciclo por bit: `CYCLE = CLK_FRE * 1000000 / BAUD_RATE`

Para 27 MHz / 115200: ~234 ciclos por bit

## Fluxo de Execução

```
Python                      FPGA                              UART
  |                          |                               |
  |-- "Emerson Duarte\n" ----->|                               |
  |                         rx_data valid                  |
  |                    rx_buf[0]='E'                   |
  |                    rx_buf[1]='m'                   |
  |                    ...                              |
  |                    rx_buf[13]='e'                  |
  |                    rx_buf[14]=\n (ignorado)          |
  |                          |                           |
  |                    rx_cnt = 14                      |
  |                    tx_cnt = 0                       |
  |                          |                           |
  |                    tx_data <= rx_buf[13]            |
  |                    tx_data_valid <= 1              |
  |                          |----------------> 'e'     |
  |                          |                           |
  |                    tx_cnt = 1                       |
  |                    tx_data <= rx_buf[12]            |
  |                          |----------------> 'd'     |
  |                          |                           |
  |                    ...                              |
  |                          |                           |
  |                          |----------------> 'E'     |
  |                          |                           |
  |<-----------------------| "eadruaD nsmreE"          |
  |                          |                           |
print("eadruaD nsmreE")
```

## Instalação e Uso

### FPGA

1. Criar projeto no Gowin EDA
2. Adicionar arquivos:
   - uart_reverse.v
   - uart_tx.v
   - uart_rx.v
3. Definir pinos:
   - clk = input
   - rst = input
   - uart_rx = input
   - uart_tx = output
4. Compilar e programar

### Python

```bash
python reverse.py
```

Alterar `SERIAL_PORT` se necessário:

```python
SERIAL_PORT = 'COM9'  # ou /dev/ttyUSB0 no Linux
```

## Correções Aplicadas

1. **Handshake UART**: Flag `sending` para sincronizar com `tx_data_ready`
2. **Detecção de newline**: Ignora `\n` no buffer
3. **Buffers**: Limite de 16 caracteres
4. **Limpeza**: Removidos imports e variáveis não usadas