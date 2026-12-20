# 🔋 Bateria

**Descubra o que está acabando com a bateria do seu Mac, antes que ela acabe.**

O Bateria fica lá em cima, ao lado do relógio, e mostra quanto tempo de bateria você ainda tem, pelo jeito como você está usando o Mac agora:

```
🔋 64% · acaba em 3h10 🟢
```

Se algum programa começar a gastar demais, ele avisa, diz qual é e o que fazer.

## Por que ele existe

Um MacBook novo, que devia durar o dia todo, estava acabando em 4 horas. A bateria estava perfeita: um pedaço do Notion tinha travado escondido, gastando energia sem parar havia dias, mesmo com o Notion fechado. Nada no Mac avisava.

O Bateria foi feito para pegar isso logo, e não quando a bateria já está em 12%.

## Como instalar (2 minutos)

1. **Abra o Terminal.** Aperte **Cmd + Espaço**, digite **Terminal** e aperte **Enter**.
2. **Copie esta linha, cole no Terminal e aperte Enter:**

   ```bash
   curl -fsSL https://raw.githubusercontent.com/Eric-Formiga/bateria-mac/main/instalar.sh | bash
   ```

3. **Espere menos de um minuto.** Quando aparecer *"🔋 Bateria instalado"*, olhe para a barra lá em cima: a 🔋 está ao lado do relógio.
4. **Permita as notificações.** O Mac vai perguntar se o Bateria pode enviar notificações: clique em **Permitir**. Sem isso, você não recebe os avisos.
5. **Pronto.** Ele abre sozinho toda vez que você ligar o Mac.

Pode fechar o Terminal. Não precisa de senha.

**Apareceu uma janela pedindo para instalar "ferramentas de desenvolvedor"?** É normal na primeira vez. Clique em **Instalar**, espere terminar (alguns minutos) e repita o passo 2.

## O que ele mostra

**Lá em cima, na barra:**

| Você vê | Significa |
|---|---|
| 🔋 64% · acaba em 6h20 🟢 | tudo normal |
| 🔋 64% · acaba em 2h45 🟡 | gastando rápido demais |
| 🔋 64% · acaba em 2h45 🟠 | tem um programa travado gastando energia |
| 🔋 8% · acaba em 25 min 🔴 | a bateria está acabando |
| 🔌 43% · cheio em 2h20 🟢 | carregando |

**Clicando na 🔋**, você vê o que está gastando mais e, se tiver um programa travado, um botão para encerrá-lo:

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

Na tomada, ele mostra também quando chega a 80% e quanto meia hora a mais rende.

**Os avisos** aparecem no canto da tela, sempre com o motivo e o que fazer:

| Quando | Exemplo |
|---|---|
| Está gastando rápido demais | "Bateria caindo 23% por hora. O Chrome está usando 4 núcleos há 12 min. Feche abas com vídeo ou páginas pesadas." |
| Um programa travou escondido | "O Notion está fechado, mas um processo dele usa 5 núcleos há 10 min. Clique na 🔋 para encerrar." |
| A bateria está acabando | "Restam uns 25 min. Ligue na tomada." |

Ele não fica repetindo: o mesmo aviso só volta depois de uma hora.

## É seguro?

- **Nada sai do seu Mac.** Ele não usa a internet e não guarda nada.
- **Ele nunca fecha nada sozinho.** O botão "Encerrar" sempre pergunta antes.
- **Ele quase não gasta bateria.** Confere tudo uma vez por minuto e fica quieto o resto do tempo.
- **O código é aberto:** qualquer pessoa pode ver exatamente o que ele faz.

## Dúvidas comuns

**Não estou vendo a 🔋 na barra.**
Se a barra estiver cheia de ícones, ela pode ficar escondida atrás do recorte da câmera. Feche alguns ícones da barra, ou segure **Cmd** e arraste a 🔋 para mais perto do relógio.

**Não chegam os avisos.**
Clique na 🔋 e em **Testar um aviso**. Se não aparecer nada, abra **Ajustes do Sistema › Notificações › Bateria** e ligue **Permitir notificações**.

**O tempo na barra muda muito.**
Ele calcula pelo uso dos últimos 10 minutos. Se você abrir algo pesado, o tempo cai; quando fechar, sobe de novo.

**Ele diz que um programa está travado, mas eu estou usando.**
É uma estimativa: ele vê um pedaço de programa trabalhando com o programa principal fechado. Se você estiver usando, é só ignorar. Ele não encerra nada sem você confirmar.

**O que ele não consegue ver?**
O brilho da tela, o Wi-Fi e o Bluetooth também gastam bateria, mas não aparecem na lista.

## Como remover

Cole no Terminal e aperte Enter:

```bash
curl -fsSL https://raw.githubusercontent.com/Eric-Formiga/bateria-mac/main/instalar.sh | bash -s remover
```

O app some da barra e para de abrir com o Mac.

## Precisa de

- Um Mac com bateria (MacBook)
- macOS 13 (Ventura) ou mais novo

---

*Bateria is a small macOS menu bar app (in Portuguese) that shows how long your battery will last and warns you when an app is draining it. Install: `curl -fsSL https://raw.githubusercontent.com/Eric-Formiga/bateria-mac/main/instalar.sh | bash`. Nothing leaves your Mac. MIT license.*

Licença [MIT](LICENSE): pode usar, copiar e modificar à vontade.
