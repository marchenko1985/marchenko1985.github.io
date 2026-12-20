# Ubuntu SMB

## Install required software

```bash
sudo apt-get install cifs-utils
```

## Create folders where mounting will happen

```bash
sudo mkdir /root/desktop
sudo mkdir /root/d
mkdir ~/desktop
mkdir ~/d
```

## Credentials

```bash
cat << EOF | sudo tee /root/.smbcredentials
username=AlexandrM
password=xxxxxxxxxx
EOF

sudo chmod 600 /root/.smbcredentials
```

## Configure persistent mounting

```bash
echo //mac.rabota.local/C$/Users/AlexandrM/Desktop /home/local/RABOTA/alexandrm/desktop cifs uid=alexandrm,credentials=/root/.smbcredentials,iocharset=utf8,sec=ntlm 0 0 | sudo tee -a /etc/fstab

echo //mac.rabota.local/C$/Users/AlexandM/Desktop /root/desktop cifs credentials=/root/.smbcredentials,iocharset=utf8,sec=ntlm 0 0 | sudo tee -a /etc/fstab

echo //mac.rabota.local/D$ /home/local/RABOTA/alexandrm/d cifs uid=alexandrm,credentials=/root/.smbcredentials,iocharset=utf8,sec=ntlm 0 0 | sudo tee -a /etc/fstab

echo //mac.rabota.local/D$ /root/d cifs credentials=/root/.smbcredentials,iocharset=utf8,sec=ntlm 0 0 | sudo tee -a /etc/fstab
```

## Mount everything

```bash
sudo mount -a
```

## Unmount share

```bash
sudo umount /root/desktop
sudo umount /home/local/RABOTA/alexandrm/desktop
```
