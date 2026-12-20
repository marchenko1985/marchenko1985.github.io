# Cache APT downloads when provisioning several Vagrant guests

Provisioning three LAMP nodes took 12 minutes in my lab. With apt-cacher-ng it took four. The two-VM example below isolates the cache and one client. The savings depend on how many packages the guests have in common.

## Vagrantfile

```ruby
Vagrant.configure(2) do |config|
  config.vm.box = "ubuntu/trusty64"

  config.vm.define "server" do |node|
    node.vm.hostname = "server"
    node.vm.network "private_network", ip: "192.168.33.11"
    node.vm.provider "virtualbox" do |vb|
      vb.name = "server"
    end
    node.vm.provision :shell, path: "Server.sh"
  end

  config.vm.define "client" do |node|
    node.vm.hostname = "client"
    node.vm.network "private_network", ip: "192.168.33.12"
    node.vm.provider "virtualbox" do |vb|
      vb.name = "client"
    end
    node.vm.provision :shell, path: "Client.sh"
  end
end
```

## Server.sh

```bash
#!/usr/bin/env bash

sudo apt-get update
sudo apt-get install -y apt-cacher-ng
```

## Client.sh

```bash
#!/usr/bin/env bash

echo 'Acquire::http { Proxy "http://192.168.33.11:3142"; };' | sudo tee /etc/apt/apt.conf.d/02proxy
```

Start the server before provisioning clients. I replaced my lab DNS name with the private IP in the Vagrantfile. Check `http://192.168.33.11:3142/acng-report.html` for hits on the second provisioning run. The setting covers HTTP repositories. The Trusty box is historical.
