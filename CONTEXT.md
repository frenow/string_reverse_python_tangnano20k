# Contexto do Projeto - Reverse UART Tang Nano 20K

## Estado Atual

Projeto funcionando corretamente. FPGA recebe string via UART e retorna a string invertida.

## Arquivos Principais

| Arquivo | Descrição |
|--------|-----------|
| `reverse.py` | Cliente Python (COM9, 115200 baud) |
| `uart/src/uart_reverse.v` | Módulo top com FSM |
| `uart/src/uart_rx.v` | Receptor UART |
| `uart/src/uart_tx.v` | Transmissor UART |
| `README.md` | Documentação completa |

## Próximos Passos Possíveis

1. **Testar com outras strings** - Modificar `message` em reverse.py
2. **Melhorar protocol** - Adicionar echo control ou CR+LF
3. **Aumentar buffer** - Modificar BUFFER_SIZE em uart_reverse.v
4. **Testar timeout** - Verificar comportamento com string grande

## Configuração Atual

- Porta: COM9
- Baud: 115200
- Clock FPGA: 27 MHz
- Buffer: 256 bytes
- Mensagem teste: "Emerson\n"

## Hardware Necessário

- Tang Nano 20K
- Cabo USB-UART (FTDI/CP2102)
- Jumpers para RX/TX

---
Última atualização: 2026-04-15