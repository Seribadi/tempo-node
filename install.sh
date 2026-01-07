#!/bin/bash

# --- RENK TANIMLAMALARI ---
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m' # No Color

echo -e "${GREEN}=====================================================${NC}"
echo -e "${GREEN}       TEMPO NODE OTOMATİK KURULUM SİHİRBAZI         ${NC}"
echo -e "${GREEN}=====================================================${NC}"
echo ""

# 1. Cüzdan Adresi İsteme
echo -e "${YELLOW}!!! ÖNEMLİ !!!${NC}"
echo "Lütfen ödüllerin yatacağı EVM (Ethereum) cüzdan adresinizi girin."
echo "Örnek: 0x123456789abcdef..."
echo ""
read -p "Cüzdan Adresiniz: " WALLET_ADDR

if [ -z "$WALLET_ADDR" ]; then
  echo -e "${RED}Hata: Cüzdan adresi girmediniz! İşlem iptal ediliyor.${NC}"
  exit 1
fi

# 2. Serverica DNS Kontrolü
echo ""
echo -e "${YELLOW}Serverica sunucusu mu kullanıyorsunuz? (DNS ayarı yapılacak)${NC}"
read -p "Evet (e) / Hayır (h): " SERVERICA_CHOICE

if [[ "$SERVERICA_CHOICE" == "e" || "$SERVERICA_CHOICE" == "E" ]]; then
    echo -e "${GREEN}Serverica DNS ayarları yapılıyor...${NC}"
    sudo mkdir -p /etc/cloud/cloud.cfg.d
    echo "network: {config: disabled}" | sudo tee /etc/cloud/cloud.cfg.d/99-disable-network-config.cfg
    
    # Netplan dosyasını otomatik düzenleme
    sudo cat <<EOF | sudo tee /etc/netplan/50-cloud-init.yaml
network:
    ethernets:
        ens3:
            dhcp4: true
            nameservers:
                addresses:
                - 1.1.1.1
                - 8.8.8.8
    version: 2
EOF
    sudo netplan apply
    sudo systemctl restart systemd-resolved
    echo -e "${GREEN}DNS ayarları tamamlandı.${NC}"
fi

# 3. Güncellemeler ve Kütüphaneler
echo ""
echo -e "${GREEN}Sistem güncelleniyor ve gerekli araçlar yükleniyor...${NC}"
sudo apt update && sudo apt -y upgrade
sudo apt install -y curl screen iptables build-essential git wget lz4 jq make gcc nano \
automake autoconf tmux htop nvme-cli pkg-config libssl-dev libleveldb-dev \
tar clang bsdmainutils ncdu unzip ca-certificates net-tools iputils-ping

# 4. Rust Kurulumu
echo ""
echo -e "${GREEN}Rust programlama dili kuruluyor...${NC}"
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
source $HOME/.cargo/env

# 5. Tempo Repo ve Derleme
echo ""
echo -e "${GREEN}Tempo indiriliyor ve derleniyor...${NC}"
echo -e "${YELLOW}(Bu işlem sunucu hızına göre 10-20 dakika sürebilir, lütfen kapatmayın.)${NC}"
cargo install --git https://github.com/tempoxyz/tempo tempo --root /usr/local --force

# 6. Key Oluşturma
echo ""
echo -e "${GREEN}Node kimliği (Key) oluşturuluyor...${NC}"
mkdir -p $HOME/tempo/keys
export PATH=/usr/local/bin:$PATH

if [ ! -f "$HOME/tempo/keys/signing.key" ]; then
    tempo consensus generate-private-key --output $HOME/tempo/keys/signing.key
    echo -e "${GREEN}Private Key başarıyla oluşturuldu.${NC}"
else
    echo -e "${YELLOW}Key zaten mevcut, üzerine yazılmadı.${NC}"
fi

# 7. Snapshot İndirme
echo ""
echo -e "${GREEN}Blok zinciri verisi (Snapshot) indiriliyor...${NC}"
mkdir -p $HOME/tempo/data
tempo download --datadir $HOME/tempo/data

# 8. Başlatma Scripti Oluşturma
echo ""
echo -e "${GREEN}Başlatma dosyası hazırlanıyor...${NC}"

cat <<EOF > $HOME/start_tempo.sh
#!/bin/bash
/usr/local/bin/tempo node --datadir /root/tempo/data \\
--chain testnet \\
--port 30303 \\
--discovery.addr 0.0.0.0 \\
--discovery.port 30303 \\
--consensus.signing-key /root/tempo/keys/signing.key \\
--consensus.fee-recipient $WALLET_ADDR
EOF

chmod +x $HOME/start_tempo.sh

# --- BİTİŞ VE İMZA ---
echo ""
echo -e "${GREEN}=====================================================${NC}"
echo -e "${GREEN}          KURULUM BAŞARIYLA TAMAMLANDI!              ${NC}"
echo -e "${GREEN}=====================================================${NC}"

# GYUZA IMZASI (ASCII ART)
echo -e "${MAGENTA}"
cat << "EOF"
      _________________________
     |                         |
     |    GYUZA'YI TAKİP ET    |
     |_________________________|
            ||
            ||
      (\__/) ||
      (•ㅅ•) || 
      / 　 づ
EOF
echo -e "${NC}"

echo -e "${CYAN}Node'u başlatmak için şu adımları yapın:${NC}"
echo ""
echo -e "1) Screen oturumu açın:   ${YELLOW}screen -S tempo${NC}"
echo -e "2) Node'u başlatın:       ${YELLOW}./start_tempo.sh${NC}"
echo ""
echo -e "Screen'den çıkmak için:   ${YELLOW}CTRL+A, sonra D${NC}"
echo -e "${GREEN}=====================================================${NC}"
