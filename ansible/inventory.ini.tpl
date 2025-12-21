[db]
%{ for name, adr in postgres_nodes ~}
${name} ansible_host=${adr.ip}
%{ endfor ~}

[k3s-master]
master_k3s_node ansible_host=${master_k3s_ip} node_ip=${master_k3s_ip}

[k3s-workers]
%{ for name, adr in k3s_nodes ~}
${name} ansible_host=${adr.ip} node_ip=${adr.ip}
%{ endfor ~}

[k3s-cluster:children]
k3s-master
k3s-workers

[all:vars]
ansible_user=root
ansible_ssh_private_key_file=~/.ssh/id_rsa
ansible_ssh_common_args=-o StrictHostKeyChecking=accept-new -o ProxyCommand="ssh -o StrictHostKeyChecking=accept-new root@${bastion_ip} -W %h:%p"