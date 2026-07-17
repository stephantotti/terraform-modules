# Tutorial: Projeto Terraform Multi-Ambiente (dev / homolog / prod)

Este documento explica, do zero, como o projeto foi montado, por que a estrutura é assim, e como as variáveis fluem entre os arquivos. A ideia é que você consiga voltar aqui daqui a 6 meses e reentender tudo sem precisar perguntar de novo.

---

## 1. Visão geral da estrutura final

```
Modules-TF/
├── modules/                    ← biblioteca de componentes reutilizáveis (nunca é rodado direto)
│   ├── network/
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── iam/
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── eks/
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   └── s3/
│       ├── main.tf
│       ├── variables.tf
│       └── outputs.tf
│
└── environments/                ← cada pasta aqui é um "projeto" independente
    ├── dev/
    │   ├── main.tf
    │   ├── variables.tf
    │   ├── terraform.tfvars
    │   ├── backend.tf
    │   └── outputs.tf
    ├── homolog/
    │   └── (mesma estrutura do dev)
    └── prod/
        └── (mesma estrutura do dev)
```

Duas pastas, dois papéis completamente diferentes:

- **`modules/`** = "receitas" reutilizáveis de como criar cada peça de infraestrutura (VPC, IAM, EKS, S3). Não têm valores reais dentro, só a lógica.
- **`environments/`** = cada subpasta é um ambiente real (dev, homolog, prod), com valores próprios, que **usa** as receitas de `modules/`.

---

## 2. O conceito central: módulo é uma função

Se você já programou, isso resolve 90% da confusão:

```python
def criar_vpc(cidr):        # a "receita" — não faz nada sozinha
    print(f"Criando VPC com {cidr}")

criar_vpc(cidr="10.0.0.0/16")   # a "chamada" — é isso que executa de verdade
```

No Terraform:

- **`modules/network/`** é a `def criar_vpc(...)` — a receita, os parâmetros que ela espera.
- **`environments/dev/main.tf`**, no bloco `module "network" { ... }`, é a **chamada** dessa receita, passando valores reais.

---

## 3. Root module: o que é e onde ele existe aqui

**Root module = a pasta onde você roda `terraform init` / `plan` / `apply`.** Não é uma pasta com nome fixo — é definida pelo lugar onde você executa o comando.

Nesse projeto, **não existe um root module único na raiz**. Existem **três roots independentes**:

```bash
cd environments/dev      # este é um root
terraform apply

cd environments/homolog  # este é outro root, com seu próprio state
terraform apply

cd environments/prod     # e este é o terceiro
terraform apply
```

`modules/` **nunca** é um root — ele só é referenciado de dentro de um bloco `module { source = "..." }`, nunca chamado diretamente.

| | Root (`environments/<env>/`) | Módulo (`modules/<nome>/`) |
|---|---|---|
| Você roda `terraform apply` aqui? | Sim | Nunca |
| Tem `terraform.tfvars`? | Sim | Não (não existe esse conceito em módulo filho) |
| Tem `backend.tf` (state próprio)? | Sim | Não |
| Recebe valores de quem? | De você, via `.tfvars` | Do root, via bloco `module { }` |

---

## 4. O fluxo completo de uma variável, do início ao fim

Vamos seguir `vpc_cidr` em todo o caminho, do valor real até o recurso na AWS.

### Passo 1 — `environments/dev/terraform.tfvars`: o valor real
```hcl
vpc_cidr = "10.0.0.0/16"
```
Aqui é onde o **número de verdade** mora. É lido automaticamente pelo Terraform quando você roda `apply` dentro de `environments/dev/`.

### Passo 2 — `environments/dev/variables.tf`: o "molde" que valida esse valor
```hcl
variable "vpc_cidr" {
  type = string
}
```
Isso diz: "esse ambiente aceita uma variável `vpc_cidr`, do tipo string". Sem essa declaração, o Terraform reclamaria que o `.tfvars` tem um valor que ninguém pediu.

### Passo 3 — `environments/dev/main.tf`: a ponte pro módulo
```hcl
module "network" {
  source   = "../../modules/network"
  vpc_cidr = var.vpc_cidr   # var.vpc_cidr aqui = o valor do passo 1
}
```
`var.vpc_cidr`, dentro desse arquivo, só pode significar uma coisa: a variável declarada no `variables.tf` **dessa mesma pasta** (passo 2). O Terraform junta todos os `.tf` de uma pasta como se fossem um arquivo só — por isso `main.tf` "enxerga" o `variables.tf` do lado.

### Passo 4 — `modules/network/variables.tf`: o módulo declara o que espera receber
```hcl
variable "vpc_cidr" {
  description = "CIDR block da VPC"
  type        = string
}
```
Repare: é uma variável **diferente** da do passo 2, mesmo tendo o mesmo nome. Elas moram em pastas diferentes e não têm ligação automática — a única coisa que as conecta é a linha escrita à mão no passo 3 (`vpc_cidr = var.vpc_cidr`).

### Passo 5 — `modules/network/main.tf`: o valor finalmente vira um recurso real
```hcl
resource "aws_vpc" "this" {
  cidr_block = var.vpc_cidr   # aqui var.vpc_cidr = a variável do passo 4
}
```

### Resumo visual do caminho completo

```
terraform.tfvars (dev)          →  "10.0.0.0/16" existe pela primeira vez
        │
        ▼
variables.tf (dev)              →  valida o tipo (string)
        │
        ▼
main.tf (dev): module "network" { vpc_cidr = var.vpc_cidr }
        │  (ponte manual: root → módulo)
        ▼
modules/network/variables.tf    →  módulo declara que espera receber vpc_cidr
        │
        ▼
modules/network/main.tf: aws_vpc.this.cidr_block = var.vpc_cidr
        │
        ▼
AWS cria a VPC de verdade com esse CIDR
```

Esse mesmo caminho se repete pra **toda** variável do projeto — `bucket_name`, `desired_size`, `kubernetes_version`, todas seguem essa cadeia de 5 passos.

---

## 5. `variables.tf` vs `terraform.tfvars`: a diferença definitiva

Essa é a dúvida que mais gera confusão, então vamos direto com uma analogia:

> `variables.tf` é a **pergunta do formulário**. `terraform.tfvars` é a **resposta preenchida**.

```hcl
# variables.tf — a pergunta
variable "max_size" {
  type    = number
  default = 2          # resposta padrão, caso ninguém preencha nada
}
```

```hcl
# terraform.tfvars — a resposta específica desse ambiente
max_size = 6
```

| | `variables.tf` | `terraform.tfvars` |
|---|---|---|
| O que define | Tipo, descrição, valor padrão (`default`) | O valor real usado nesse ambiente |
| Quantas cópias existem | 1 por pasta (root ou módulo), sempre **igual** em conteúdo entre ambientes | 1 por ambiente, **diferente** em cada um |
| É lido automaticamente? | Sim, sempre | Sim, mas só se tiver esse nome exato (`terraform.tfvars`) |
| Você versiona no Git? | Sempre | Sim, exceto se tiver segredo (senha, chave privada) — aí usa variável de ambiente ou secret manager |
| Existe em módulos filhos? | Sim (`modules/network/variables.tf`) | **Não** — módulo filho nunca lê `.tfvars`, só recebe valor via bloco `module { }` |

Se você só tivesse `variables.tf` com `default`, todo ambiente usaria o mesmo valor — não faria sentido ter dev/homolog/prod separados. Se você só tivesse `.tfvars` sem `variables.tf`, o Terraform não saberia validar tipo nenhum.

---

## 6. `main.tf` do root: os 4 módulos sendo chamados

```hcl
# environments/dev/main.tf

terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

locals {
  common_tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

module "network" {
  source = "../../modules/network"

  project_name         = var.project_name
  environment          = var.environment
  vpc_cidr             = var.vpc_cidr
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs
  availability_zones   = var.availability_zones
  tags                 = local.common_tags
}

module "iam" {
  source = "../../modules/iam"

  project_name = var.project_name
  environment  = var.environment
  tags         = local.common_tags
}

module "eks" {
  source = "../../modules/eks"

  project_name        = var.project_name
  environment          = var.environment
  kubernetes_version   = var.kubernetes_version
  cluster_role_arn     = module.iam.cluster_role_arn      # ← output de outro módulo, não var.
  node_role_arn         = module.iam.node_role_arn          # ← idem
  subnet_ids            = module.network.private_subnet_ids # ← idem
  node_instance_types   = var.node_instance_types
  desired_size          = var.desired_size
  min_size              = var.min_size
  max_size              = var.max_size
  tags                  = local.common_tags
}

module "s3" {
  source = "../../modules/s3"

  project_name = var.project_name
  environment  = var.environment
  bucket_name  = var.bucket_name
  tags         = local.common_tags
}
```

Repare que existem **3 fontes diferentes** de valor nesse arquivo, e é importante saber diferenciar:

| Prefixo | Significa | Exemplo |
|---|---|---|
| `var.xxx` | Vem do `variables.tf`/`terraform.tfvars` **dessa mesma pasta** (o root) | `var.vpc_cidr` |
| `local.xxx` | Vem de um bloco `locals { }`, calculado dentro do próprio `main.tf` — não é digitado por ninguém, é montado na hora | `local.common_tags` |
| `module.x.y` | Vem de um **output** de outro módulo já criado — só existe depois que aquele módulo rodou | `module.iam.cluster_role_arn` |

Isso explica por que `eks` depende de `iam` e `network`: ele precisa dos outputs deles (`cluster_role_arn`, `subnet_ids`) pra conseguir existir. O Terraform entende essa dependência sozinho e cria na ordem certa (`network`/`iam` primeiro, `eks` depois).

---

## 7. Por que `modules/` fica fora de `environments/`

```
Modules-TF/
├── modules/          ← 1 cópia só, compartilhada pelos 3 ambientes
└── environments/
    ├── dev/      → source = "../../modules/network"  ┐
    ├── homolog/  → source = "../../modules/network"  ├─ todos apontam pro MESMO módulo
    └── prod/     → source = "../../modules/network"  ┘
```

Se cada ambiente tivesse sua própria cópia de `modules/`, corrigir um bug exigiria lembrar de corrigir em 3 lugares. Com uma cópia só, todo ambiente roda **exatamente a mesma lógica**, variando apenas os valores do `.tfvars`.

O `../../` sobe duas pastas a partir de `environments/dev/main.tf`: primeiro pra `environments/`, depois pra `Modules-TF/`, onde `modules/` está.

---

## 8. Versionamento dos módulos com Git

Enquanto o projeto está em desenvolvimento, usar caminho local (`../../modules/network`) é prático. Mas quando o módulo estabiliza, vale "congelar" uma versão — assim, atualizar o módulo não quebra os ambientes de uma hora pra outra.

### Passo 1 — Commitar os módulos

```bash
cd Modules-TF
git add modules/
git commit -m "feat: versão inicial dos módulos network, iam, eks, s3"
```

### Passo 2 — Criar uma tag por módulo (prefixando o nome evita conflito)

```bash
git tag -a network-v1.0.0 -m "v1.0.0 do módulo network"
git tag -a iam-v1.0.0     -m "v1.0.0 do módulo iam"
git tag -a eks-v1.0.0     -m "v1.0.0 do módulo eks"
git tag -a s3-v1.0.0      -m "v1.0.0 do módulo s3"

git push origin --tags
```

### Passo 3 — Trocar o `source` do local pro Git, travado na tag

Antes (caminho local, sempre pega a versão mais recente do disco):
```hcl
module "network" {
  source = "../../modules/network"
  ...
}
```

Depois (versão travada via Git):
```hcl
module "network" {
  source = "git::https://github.com/seu-usuario/Modules-TF.git//modules/network?ref=network-v1.0.0"
  ...
}
```

- `git::` → avisa o Terraform que a fonte é um repositório git.
- `//modules/network` → subpasta dentro do repo onde esse módulo mora.
- `?ref=network-v1.0.0` → trava exatamente nessa tag. Mudanças futuras no módulo não afetam esse ambiente até você trocar o `ref` manualmente.

### Passo 4 — Atualizar quando quiser

```bash
# 1. Edite o módulo, teste, e crie uma nova tag
git tag -a network-v1.1.0 -m "adiciona suporte a NAT Gateway"
git push origin network-v1.1.0

# 2. No ambiente que quer atualizar, troque o ref:
# ?ref=network-v1.0.0  →  ?ref=network-v1.1.0

# 3. Force o Terraform a buscar a nova versão:
terraform init -upgrade
```

### Regra prática de versionamento (SemVer)

| Mudou o quê | Tipo de versão | Exemplo |
|---|---|---|
| Corrigiu um bug, sem quebrar nada | PATCH | `v1.0.0` → `v1.0.1` |
| Adicionou uma variável opcional (com `default`) ou um recurso novo, compatível | MINOR | `v1.0.1` → `v1.1.0` |
| Renomeou/removeu uma variável obrigatória, ou mudou o comportamento existente | MAJOR | `v1.1.0` → `v2.0.0` |

### Por que isso importa na prática

Sem versionamento, `source = "../../modules/network"` está sempre "na última versão" — qualquer alteração no módulo afeta **imediatamente** todos os ambientes que o usam. Com `ref=` travado:

- **Previsibilidade**: `apply` em produção não muda sozinho por uma edição feita no módulo pra outro ambiente.
- **Rollback fácil**: se `v1.1.0` quebrar algo, volta pro `ref=network-v1.0.0` e reaplica.
- **Atualização controlada**: dev pode testar `v1.1.0` primeiro; prod só sobe quando você decidir trocar o `ref` lá.

### Comandos Git essenciais pra esse fluxo

```bash
git tag -a <tag> -m "mensagem"     # cria tag anotada
git push origin <tag>              # publica a tag
git tag -l                         # lista todas as tags
git tag -d <tag>                   # apaga tag localmente
git push origin --delete <tag>     # apaga tag no remoto
terraform init -upgrade            # força buscar a nova ref
```

---

## 9. Checklist mental pra nunca mais se perder

Quando bater dúvida de "onde essa variável vem", pergunte nessa ordem:

1. **Tem `var.` na frente?** → vem do `variables.tf`/`.tfvars` **dessa mesma pasta**.
2. **Tem `local.` na frente?** → foi calculado ali mesmo, num bloco `locals { }`.
3. **Tem `module.algo.` na frente?** → é um `output` de outro módulo que já rodou antes.
4. **Estou dentro de `modules/`?** → aqui nunca existe `.tfvars`; tudo vem de fora, via bloco `module { }` no root.
5. **Estou dentro de `environments/<env>/`?** → aqui sim tem `.tfvars` próprio, e é essa pasta que é o root de verdade.