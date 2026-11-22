#!/usr/bin/env bash
set -euo pipefail

PUBLIC_IP=$(terraform -chdir=../terraform output -raw public_ip)
KEY_PATH=$(terraform -chdir=../terraform output -raw private_key_path)

cat > inventory.ini <<EOF
[web]
${PUBLIC_IP} ansible_user=ec2-user ansible_ssh_private_key_file=${KEY_PATH} ansible_python_interpreter=/usr/bin/python3
EOF

echo "inventory.ini generated for ${PUBLIC_IP}"
