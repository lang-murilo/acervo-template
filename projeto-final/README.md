# Projeto final - O Acervo herdado

## O pedido

> Oi! Sou o dono do Acervo. Um consultor montou a nossa infraestrutura na AWS e foi embora. Ele deixou o código aqui nesta pasta e disse que "está tudo pronto". Desde então, o site às vezes funciona e às vezes não, e eu não durmo tranquilo.
>
> Preciso que você assuma. O que eu espero:
>
> 1. **O site no ar.** Se um dos datacenters da AWS cair, o Acervo continua funcionando.
> 2. **Não perder dados.** Se o banco der problema, aceito perder no máximo os últimos **5 minutos** de cadastros.
> 3. **Ninguém de fora** mexendo no banco nem nas capas. Só o próprio Acervo.
> 4. **Alguém avisado** quando o site começar a dar erro. Hoje eu fico sabendo pelos clientes.
> 5. **O relatório diário** continua saindo.
> 6. **Tudo isso por até US$ 150 por mês.** Não tenho mais que isso.
>
> Me explique o que estava errado, o que você mudou e quanto vai custar.

## O que você recebe

O Terraform desta pasta sobe a arquitetura inteira: rede, banco, capas, o app no ECS atrás do balanceador, o relatório em Lambda, alarmes e um dashboard. Ele roda sem erro. Mas o consultor deixou **1 defeito** que impede o Acervo de funcionar direito e **6 problemas de arquitetura** que vão contra as boas práticas que você estudou no curso.

Você não precisa escrever muito Terraform. Cada correção é pequena: uma linha, um valor, um bloco que faltou. O trabalho é **descobrir** o que está errado e **decidir** como corrigir.

## Regras

- Trabalhe na pasta `projeto-final/terraform` do **seu** repositório.
- Para cada problema que achar, registre em `decisoes/achados.md` (modelo abaixo).
- Os requisitos 1, 2 e 6 brigam entre si. Não existe uma resposta única: decida, faça a conta na calculadora (https://calculator.aws) e justifique. Se escolher não atender algum requisito por inteiro, diga qual, por quê, e qual o risco que o dono está aceitando.
- Pode mudar mais coisas além dos problemas plantados, desde que registre e justifique.

## Modelo do `decisoes/achados.md`

| # | O que estava errado | Como descobriu | Pilar do Well-Architected | Risco | O que mudou | Evidência |
|---|---|---|---|---|---|---|
| 1 | | | | | | |

E, abaixo da tabela, uma seção **Decisão de arquitetura**: como ficaram os requisitos 1, 2 e 6, com o custo mensal estimado da sua versão e o que ficou de fora do orçamento.

## Como rodar

O passo a passo, as evidências e a rubrica estão no lab da etapa 12.
