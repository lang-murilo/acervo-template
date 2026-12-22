# Terraform do Acervo

Aqui mora a infraestrutura do seu projeto, em código. Ela cresce em três momentos do curso:

| Etapa | O que entra aqui |
|---|---|
| 2 | Você escreve: a role do app e o orçamento da etapa 1 (`iam.tf` e `orcamento.tf`) |
| 3 a 6 | O código de cada camada chega pronto no template. Leia, compare com o que você fez no console e copie para cá |
| 7 | Você sobe tudo de uma vez numa conta limpa, com um `terraform apply` |
| 12 | O projeto final fica em `projeto-final/`: você herda uma arquitetura com problemas, corrige e entrega |

Como rodar no CloudShell do lab:

```bash
git clone https://github.com/<seu-usuario>/<seu-repositorio>.git
cd <seu-repositorio>/terraform
terraform init
terraform plan
terraform apply
# ... confira o que subiu ...
terraform destroy
```

O state fica no CloudShell e some com o lab. Como você destrói tudo no fim, isso não é problema.
