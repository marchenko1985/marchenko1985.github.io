# Define one or several VirtualBox guests in a Vagrantfile

I used [Vagrant](https://developer.hashicorp.com/vagrant) to give each guest a hostname, private IP and shared project directory. With the VirtualBox provider on Windows, `dmode` and `fmode` set different directory and file permissions inside the guest. My original modes were very permissive. Choose narrower ones for shared systems.

These 2014 examples record the old boxes and download locations. Substitute trusted, supported images before running them.

## One Ubuntu guest

```ruby
Vagrant.configure("2") do |config|
	config.vm.define "ubuntu" do |machine|
		machine.vm.box = "precise32"
		machine.vm.box_url = "http://files.vagrantup.com/precise32.box"
		machine.vm.hostname = "example.com"
		machine.vm.network :private_network, ip: "192.168.33.10"
		machine.vm.synced_folder "src/", "/home/vagrant/src", create: true, mount_options: ["dmode=777","fmode=666"]
		machine.vm.provider "virtualbox" do |v|
			v.name = "example.com"
			v.memory = 256
		end
	end
end
```

## Generate guests from a table

```ruby
hosts = {
		"ubuntu" => {
		"box" => "precise64",
		"url" => "http://files.vagrantup.com/precise64.box",
		"ip" => "192.168.33.101"
	},
	"debian" => {
		"box" => "debian7",
		"url" => "http://puppet-vagrant-boxes.puppetlabs.com/debian-70rc1-x64-vbox4210-nocm.box",
		"ip" => "192.168.33.102"
	},
	"centos" => {
		"box" => "centos6",
		"url" => "http://puppet-vagrant-boxes.puppetlabs.com/centos-64-x64-vbox4210-nocm.box",
		"ip" => "192.168.33.103"
	}
}

Vagrant.configure("2") do |config|
	hosts.each do |name, options|
		config.vm.define name do |machine|
			machine.vm.box = options['box']
			machine.vm.box_url = options['url']
			machine.vm.hostname = "%s" % name
			machine.vm.network :private_network, ip: options['ip']

			machine.vm.synced_folder "%s/" % name, "/home/vagrant", create: true, mount_options: ["dmode=777","fmode=666"]

			machine.vm.provider "virtualbox" do |v|
				v.name = name
				v.memory = 256
			end
		end
	end
end
```

Use `vagrant up` to create or start guests and `vagrant reload` after changing VM settings. Specify a machine name to target one guest. `halt` shuts it down, `suspend` saves state and `resume` restores it. `destroy` removes the guest and its local disk.
