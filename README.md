# 🔋 Bateria

Um app pequeno para a barra do menu do Mac que mostra **quanto falta para a bateria acabar**, **o que está gastando** e **avisa quando algo sai do normal**, como um programa travado comendo a bateria em segundo plano.

```
🔋 64% · acaba em 3h10 🟢        fora da tomada
🔌 43% · cheio em 2h20 🟢        carregando
```

*English below.*

## Instalar

Cole no Terminal:

```bash
curl -fsSL https://raw.githubusercontent.com/Eric-Formiga/bateria-mac/main/instalar.sh | bash
```

Em menos de um minuto a 🔋 aparece na barra, perto do relógio. Quando o macOS perguntar, **permita as notificações** para receber os avisos.

O comando baixa o código, roda os testes e **compila o app no seu Mac**. Por isso o macOS não pede para liberar um app baixado, e não é preciso senha de administrador. Quer ver antes o que ele faz? Leia o [`instalar.sh`](instalar.sh).

**Precisa de:** um Mac com bateria, macOS 13 ou mais novo e as ferramentas de desenvolvedor da Apple. Se elas faltarem, o instalador abre a janela para instalá-las; depois é só rodar o comando de novo.

**Remover:**

```bash
curl -fsSL https://raw.githubusercontent.com/Eric-Formiga/bateria-mac/main/instalar.sh | bash -s remover
```

## O que ele mostra

**Na barra:** a carga e o tempo até acabar, pelo gasto real dos últimos 10 minutos. Na tomada, o tempo até encher. O sinal no fim é o status:

| Status | Quando |
|---|---|
| 🟢 Tudo normal | nada fora do comum |
| 🟡 Gastando rápido demais | 18% por hora ou mais |
| 🟠 Programa travado | um app fechado deixou um processo usando o processador |
| 🔴 Bateria acabando | faltam 30 minutos ou 10% |

**Ao clicar:**

```
🟠 Programa travado
Gastando 23% por hora · acaba em 2h45
──────────────────────────────
O que mais usa o processador
   Notion: 5 núcleos · há 20 min
   Google Chrome: 12% de um núcleo
──────────────────────────────
Encerrar o processo travado do Notion…
Testar um aviso
```

Na tomada, mostra também quando chega a 80% e quanto meia hora a mais rende.

**Avisos**, no canto da tela, com o motivo e o que fazer:

| Situação | Exemplo |
|---|---|
| Gastando rápido demais | "Bateria caindo 23% por hora. Jogo está usando 4 núcleos há 12 min. Se não estiver usando, feche." |
| Programa travado | "O Notion está fechado, mas um processo dele usa 5 núcleos há 10 min. Clique na 🔋 para encerrar." |
| Bateria baixa | "Restam uns 25 min. Ligue na tomada." |

O mesmo aviso só se repete depois de uma hora.

## Privacidade e segurança

- **Nada sai do seu Mac:** ele não usa a internet e não guarda histórico em disco.
- **Nunca encerra um programa sozinho:** o botão pede confirmação, e de novo antes de forçar.
- Lê a bateria pelo próprio macOS (IOKit) e os programas pelo `ps`, uma vez por minuto. Usa quase nada de processador.

## Limites

- O motivo é estimado pelo uso do processador. Brilho da tela, rede e Bluetooth também gastam bateria e não aparecem.
- "Programa travado" é um palpite: um processo auxiliar cujo app principal fechou. Apps que trabalham em segundo plano de propósito, como Docker e Dropbox, ficam de fora.

## Desenvolvimento

Swift puro, sem dependências. As regras ficam em `src/Logic.swift`, sem acesso ao sistema, e são testadas em `tests/main.swift`. Os limites dos avisos estão em `Limits`.

```bash
git clone https://github.com/Eric-Formiga/bateria-mac && cd bateria-mac
./instalar.sh                                               # testa, compila e instala
~/Applications/Bateria.app/Contents/MacOS/Bateria --ver     # mostra no terminal o que iria para a barra
```

---

## English

**Bateria** is a tiny macOS menu bar app (UI in Portuguese) that shows how long your battery will last based on real recent usage, which apps are draining it, and warns you about fast drain, apps stuck in the background and low battery. It never closes anything without asking, and nothing leaves your Mac.

Install with `curl -fsSL https://raw.githubusercontent.com/Eric-Formiga/bateria-mac/main/instalar.sh | bash` (builds locally, so no Gatekeeper prompt; needs macOS 13+, a battery and the Xcode Command Line Tools). Remove with the same command followed by `| bash -s remover`.

## Licença

[MIT](LICENSE)
