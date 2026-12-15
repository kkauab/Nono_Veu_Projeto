# Senu/Quaternius v7 — meia-capa no ombro esquerdo

A meia-capa cobre parte da ombreira esquerda e tem uma aba visível pela frente. O tecido cai perto do dorso e termina em diagonal na altura do quadril. O verde-petróleo é mais claro que o da faixa do pescoço. Quando o braço cruza o ombro, a aba se recolhe e volta a abrir conforme o braço desce.

O laboratório usa os mesmos clipes corporais e armas da v6. A malha da capa é atualizada por pose no 3D ao vivo. A folha de sprites usa as mesmas poses e o mesmo apoio dos pés.

## Jogar

Feche a janela anterior e abra TESTAR_SENU_QUATERNIUS_V7.cmd. A janela indica Senu v7. WASD ou setas movem, Shift corre e Espaço esquiva. Tab troca de arma. J/F fazem os golpes, Q usa o especial, X alterna os efeitos e 2/3 trocam entre 3D e sprites.

O executável e o ZIP portátil ficam em build/senu_quaternius_v7/. O teste usa uma pasta de dados própria. A versão anterior pode ser aberta em TESTAR_SENU_QUATERNIUS_V6.cmd.

## Produção

O gerador em tools/blender/senu_quaternius_v7/build_mantle.py usa a fonte corporal da v6. A fonte v7 em blender/personagens/senu_quaternius_v7/senu.blend mostra o novo formato da capa em repouso. O tecido animado e seu tom final são aplicados no laboratório. As poses foram calculadas para as animações do teste.

As capturas no piso do laboratório ficam em qa/senu_quaternius_v7/. Em capa_em_movimento.png, as linhas mostram corrida, primeiro contato do golpe leve de adagas, golpe forte de adagas e esquiva.

## Verificação

- O gerador verificou 52 movimentos e 2.221 amostras. A checagem independente contou 1.795 combinações de pose e tempo em repouso, corrida, esquiva, golpes de adagas e ações da Chave-Lança. Ela verificou o tecido inteiro contra braços e braceletes e o tecido livre contra o corpo.
- Os 5.584 sprites foram renderizados novamente. As 360 comparações com o 3D ao vivo passaram, assim como 1.291 verificações de comandos e atlas e 218 de entrada e contatos das adagas.
- O executável abriu as três apresentações. O ZIP e o hash do executável foram conferidos. Os testes usaram a cena de laboratório.
