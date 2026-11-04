#!/bin/bash -eu

setup_progress "configuring ssh"

# If requested, add the desired SSH public key into /root/.ssh/authorized_keys
if [ -n "${SSH_ROOT_PUBLIC_KEY:-}" ]
then
  ssh_dir='/root/.ssh'
  mkdir -p $ssh_dir
  echo "${SSH_ROOT_PUBLIC_KEY}" > "${ssh_dir}/authorized_keys"
fi

# If requested, disable SSH Password Authentication
if [ "${SSH_DISABLE_PASSWORD_AUTHENTICATION:-false}" = "true" ]
then
  sed -i 's/#PasswordAuthentication yes/PasswordAuthentication no/' '/etc/ssh/sshd_config'
  systemctl reload sshd
fi

# sshd marks its packets af21/cs1, which Wi-Fi sends in the background queue. Some access points
# starve that queue: logins then hang and reset after ~25 s while HTTP and ping work fine (a UniFi
# U7PG2, 2026-10-24). Use normal priority; it takes effect at the reboot that ends setup.
if [ -d /etc/ssh/sshd_config.d ]
then
  echo "IPQoS none" > /etc/ssh/sshd_config.d/teslausb-ipqos.conf
fi

setup_progress "done configuring ssh"
