#!/bin/bash

set -e

if [[ "$HOSTNAME" != "archiso" ]]; then
    clear
    printf "You are not in an Arch ISO environment! This script is meant for installing Arch AND setting it up, not just setting it up!\n"
    sleep 1.6
    exit 1
fi

clear
echo "A Simpler Archinstall"
sleep 1
clear

printf "WARNING!\nThis is NOT a replacement for Archinstall, Archinstall is objectively better than this script in every way!\nThis script is more suited for people who want the install process to be even faster!\n"
sleep 6
clear
printf "Hello! This is a script to install Arch Linux.\n"
printf "Please select the drive/partition you want to install on.\n\n"

sleep 2
lsblk

read -rp "Tell me your install victim (for example, /dev/sda or /dev/nvme0n1): " diskChoice

printf "\n%s selected!\n" "$diskChoice"
sleep 2
clear

PS3=$'Would you like to continue? This will wipe your data to install Arch!\nChoose an option: '

options=("Yes" "No")

select opt in "${options[@]}"; do
    case "$opt" in

        "Yes")
            break
            ;;

        "No")
            exit
            ;;

        *)
            echo "Invalid option: $REPLY"
            sleep 1.6
            ;;

    esac
done

echo
echo "Creating EFI and root partitions..."

fdisk "$diskChoice" <<EOF
g
n
1

+1G
t
1
n
2


w
EOF

clear
lsblk -f "$diskChoice"

echo "Give me the EFI partition."
echo "It should be something like /dev/sda1 or /dev/nvme0n1p1."
echo "It is the 1GB partition."

read -rp "EFI PARTITION: " efiPart

clear
lsblk -f "$diskChoice"

echo "Give me the root partition."
echo "It should be something like /dev/sda2 or /dev/nvme0n1p2."

read -rp "ROOT PARTITION: " rootPart

echo
echo "Formatting EFI partition..."
mkfs.fat -F 32 "$efiPart"

echo "Formatting root partition..."
mkfs.ext4 -F "$rootPart"

echo "Mounting partitions..."

mount "$rootPart" /mnt
mount --mkdir "$efiPart" /mnt/boot

echo "Checking internet capabilities..."

if ! ping -c 5 ping.archlinux.org >/dev/null 2>&1; then
    echo "You don't have a stable internet connection!"
    sleep 1.6
    exit 1
fi

echo "Internet connection looks good!"

echo "Installing Arch Linux..."

pacman-key --init
pacstrap -K /mnt sudo \
                 openssh \
                 networkmanager \
                 linux \
                 base-devel \
                 linux \
                 linux-firmware \
                 grub \
                 git \
                 efibootmgr \
                 os-prober \
                 starship \
                 fish \
                 fastfetch \
                 vlc \
                 usbutils \
                 vim \
                 nano \
                 micro \
                 nvim \
                 eza \
                 btop \
                 htop \
                 wget \
                 curl \

echo "Generating fstab..."

genfstab -U /mnt >> /mnt/etc/fstab

cat > /mnt/root/chroot-install.sh <<'CHROOT_SCRIPT'
#!/bin/bash

set -e

echo
echo "Entering installed Arch Linux environment..."
echo

hwclock --systohc

sed -i 's/^#en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen

locale-gen

echo "LANG=en_US.UTF-8" > /etc/locale.conf

echo "What would you like your hostname to be?"
echo "For example: archlinux or mycomputer"
echo "It cannot contain spaces or special characters."

read -rp "HOSTNAME: " hostChoice

echo "$hostChoice" > /etc/hostname

echo "Choose your root password."

read -rsp "PASSWORD: " rootPass

printf 'root:%s\n' "$rootPass" | chpasswd

unset rootPass


echo "Generating initramfs..."

mkinitcpio -P

echo
echo "Installing GRUB..."

if [[ "$(uname -m)" == "x86_64" ]]; then

    grub-install --target=x86_64-efi --efi-directory=/boot --bootloader-id=GRUB

elif [[ "$(uname -m)" == "aarch64" ]]; then

    grub-install --target=aarch64-efi --efi-directory=/boot --bootloader-id=GRUB

else

    echo "Unsupported architecture: $(uname -m)"
    exit 1

fi

cat > /etc/default/grub <<'GRUBEOF'
# GRUB boot loader configuration

GRUB_DEFAULT=0
GRUB_TIMEOUT=5
GRUB_DISTRIBUTOR="Arch"

GRUB_CMDLINE_LINUX_DEFAULT="loglevel=7"
GRUB_CMDLINE_LINUX=""

GRUB_PRELOAD_MODULES="part_gpt part_msdos"

# GRUB_ENABLE_CRYPTODISK=y

GRUB_TIMEOUT_STYLE=menu

GRUB_TERMINAL_INPUT=console

# GRUB_TERMINAL_OUTPUT=console

GRUB_GFXMODE=auto

GRUB_GFXPAYLOAD_LINUX=keep

# GRUB_DISABLE_LINUX_UUID=true

GRUB_DISABLE_RECOVERY=true

# GRUB_COLOR_NORMAL="light-blue/black"
# GRUB_COLOR_HIGHLIGHT="light-cyan/blue"

# GRUB_BACKGROUND="/path/to/wallpaper"
# GRUB_THEME="/path/to/gfxtheme"

# GRUB_INIT_TUNE="480 440 1"

# GRUB_DEFAULT=saved
# GRUB_SAVEDEFAULT=true

# GRUB_DISABLE_SUBMENU=y

GRUB_DISABLE_OS_PROBER=false
GRUBEOF

echo "Generating GRUB configuration..."

grub-mkconfig -o /boot/grub/grub.cfg

echo "What would you like your username to be?"

read -rp "USERNAME: " userChoice

useradd -m -G wheel "$userChoice"

echo "Choose a password for your user."

read -rsp "PASSWORD: " userPass

printf '%s:%s\n' "$userChoice" "$userPass" | chpasswd

unset userPass

echo "Configuring sudo..."

echo "%wheel ALL=(ALL:ALL) ALL" >> /etc/sudoers

echo "Enabling services..."

systemctl enable NetworkManager

mkdir -p "/home/$userChoice/.config/fish"
mkdir -p "/home/$userChoice/.config/fastfetch"
mkdir -p "/home/$userChoice/.config/starship"
cat <<'FISH' > "/home/$userChoice/.config/fish/config.fish"
function fish_greeting
    fastfetch
end

# Format man pages
set -x MANROFFOPT "-c"
set -x MANPAGER "sh -c 'col -bx | bat -l man -p'"

# Set settings for https://github.com/franciscolourenco/done
set -U __done_min_cmd_duration 10000
set -U __done_notification_urgency_level low

## Environment setup
# Apply .profile: use this to put fish compatible .profile stuff in
if test -f ~/.fish_profile
  source ~/.fish_profile
end

# Append common directories for executable files to /home/eric/.local/bin:/usr/local/sbin:/usr/local/bin:/usr/bin:/var/lib/flatpak/exports/bin:/usr/lib/jvm/default/bin:/usr/bin/site_perl:/usr/bin/vendor_perl:/usr/bin/core_perl:/usr/lib/rustup/bin
fish_add_path ~/.local/bin ~/.cargo/bin ~/Applications/depot_tools

## Functions
# Functions needed for !! and !$ https://github.com/oh-my-fish/plugin-bang-bang
function __history_previous_command
  switch (commandline -t)
  case "!"
    commandline -t [1]; commandline -f repaint
  case "*"
    commandline -i !
  end
end

function __history_previous_command_arguments
  switch (commandline -t)
  case "!"
    commandline -t ""
    commandline -f history-token-search-backward
  case "*"
    commandline -i '$'
  end
end

if [ "" = fish_vi_key_bindings ];
  bind -Minsert ! __history_previous_command
  bind -Minsert '$' __history_previous_command_arguments
else
  bind ! __history_previous_command
  bind '$' __history_previous_command_arguments
end

# Fish command history
function history
    builtin history --show-time='%F %T ' 
end

function backup --argument filename
    cp  .bak
end

# Copy DIR1 DIR2
function copy
    set count (count  | tr -d \n)
    if test "" = 2; and test -d "[1]"
        set from (echo [1] | trim-right /)
        set to (echo [2])
        command cp -r  
    else
        command cp 
    end
end

## Useful aliases
# Replace ls with eza
alias ls='eza -al --color=always --group-directories-first --icons=always' # preferred listing
alias la='eza -a --color=always --group-directories-first --icons=always'  # all files and dirs
alias ll='eza -l --color=always --group-directories-first --icons=always'  # long format
alias lt='eza -aT --color=always --group-directories-first --icons=always' # tree listing
alias l.="eza -a | grep -e '^\.'"                                     # show only dotfiles

# Common use
alias grubup="sudo grub-mkconfig -o /boot/grub/grub.cfg"
alias fixpacman="sudo rm /var/lib/pacman/db.lck"
alias tarnow='tar -acf '
alias untar='tar -zxvf '
alias wget='wget -c '
alias psmem='ps auxf | sort -nr -k 4'
alias psmem10='ps auxf | sort -nr -k 4 | head -10'
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias .....='cd ../../../..'
alias ......='cd ../../../../..'
alias dir='dir --color=auto'
alias vdir='vdir --color=auto'
alias grep='grep --color=auto'

alias apt='sudo apt'

alias jctl="journalctl -p 3 -xb"

alias rip="expac --timefmt='%Y-%m-%d %T' '%l\t%n %v' | sort | tail -200 | nl"
alias dnf='sudo dnf'
alias nala='sudo nala'
alias pacman='sudo pacman'
alias vim='nvim'
set -Ux STARSHIP_CONFIG "/home/$USER/.config/starship/starship.toml"
alias yt-dlp='yt-dlp -f "bestaudio" -x --audio-format mp3 --embed-metadata --embed-thumbnail -o "%(title)s.%(ext)s"'
starship init fish | source
FISH

cat <<FAST > "/home/$userChoice/.config/fastfetch/config.jsonc"
{
  "": "https://github.com/fastfetch-cli/fastfetch/raw/master/doc/json_schema.json",
  "modules": [
    "title",
        "separator",
        "os",
        "uptime",
        "host",
        "disk",
        "memory",
        "packages",
        "kernel",
        "terminal",
        "cpu",
        "gpu",
        "localip",
        "battery",
        "break",
        "colors"
  ]
}
FAST

cat <<'STAR' > "/home/$userChoice/.config/starship/starship.toml"
add_newline = true
# Pipes ╰─ ╭─
# Powerline symbols                                     
# Wedges 🭧🭒 🭣🭧🭓
# Random noise 🬖🬥🬔🬗
# Cool stuff 󰜥   

# format = """
# $directory $fill $git_branch $cmd_duration
#  $character"""
format = """
$cmd_duration $directory$git_branch
  $character"""

[fill]
symbol = '-'
style = 'fg:245'

# Replace the "❯" symbol in the prompt with "➜"
[character]                            # The name of the module we are configuring is "character"
success_symbol = "[ ](bold fg:243)"
error_symbol = "[ ](bold fg:244)"

# Disable the package module, hiding it from the prompt completely
[package]
disabled = true

[git_branch]
style = "bg: 252"
symbol = "󰘬"
truncation_length = 12
truncation_symbol = ""
format = " 󰜥 [](bold fg:252)[$symbol $branch(:$remote_branch)](fg:235 bg:252)[ ](bold fg:252)"

[git_commit]
commit_hash_length = 4
tag_symbol = " "

[git_state]
format = '[\($state( $progress_current of $progress_total)\)]($style) '
cherry_pick = "[🍒 PICKING](bold red)"

[git_status]
conflicted = " 🏳 "
ahead = " 🏎💨 "
behind = " 😰 "
diverged = " 😵 "
untracked = " 🤷 ‍"
stashed = " 📦 "
modified = " 📝 "
staged = '[++\($count\)](green)'
renamed = " ✍️ "
deleted = " 🗑️ "

[hostname]
ssh_only = false
format =  "[•$hostname](bg:252 bold fg:235)[](bold fg:252)"
trim_at = ".companyname.com"
disabled = false

[line_break]
disabled = false

[memory_usage]
disabled = true
threshold = -1
symbol = " "
style = "bold dimmed green"

[time]
disabled = true
format = '🕙[\[ $time \]]($style) '
time_format = "%T"

[username]
style_user = "bold bg:252 fg:235"
style_root = "red bold"
format = "[](bold fg:252)[$user]($style)"
disabled = false
show_always = true

[directory]
home_symbol = " "
read_only = "  "
style = "bg:255 fg:240"
truncation_length = 2
truncation_symbol = ".../"
format = '[](bold fg:255)[󰉋 → $path]($style)[](bold fg:255)'


[directory.substitutions]
"Desktop" = "  "
"Documents" = "  "
"Downloads" = "  "
"Music" = " 󰎈 "
"Pictures" = "  "
"Videos" = "  "
"GitHub" = " 󰊤 "

[cmd_duration]
min_time = 0
format = '[](bold fg:252)[󰪢 $duration](bold bg:252 fg:235)[](bold fg:252)'
STAR

cat <<'BASH' > "/home/$userChoice/.bashrc"
fastfetch
## Useful aliases
# Replace ls with eza
alias ls='eza -al --color=always --group-directories-first --icons=always' # preferred listing
alias la='eza -a --color=always --group-directories-first --icons=always'  # all files and dirs
alias ll='eza -l --color=always --group-directories-first --icons=always'  # long format
alias lt='eza -aT --color=always --group-directories-first --icons=always' # tree listing
alias l.="eza -a | grep -e '^\.'"                                     # show only dotfiles

# Common use
alias grubup="sudo grub-mkconfig -o /boot/grub/grub.cfg"
alias fixpacman="sudo rm /var/lib/pacman/db.lck"
alias tarnow='tar -acf '
alias untar='tar -zxvf '
alias wget='wget -c '
alias psmem='ps auxf | sort -nr -k 4'
alias psmem10='ps auxf | sort -nr -k 4 | head -10'
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias .....='cd ../../../..'
alias ......='cd ../../../../..'
alias dir='dir --color=auto'
alias vdir='vdir --color=auto'
alias grep='grep --color=auto'

alias apt='sudo apt'

alias cleanup='sudo pacman -Rns (pacman -Qtdq)'

alias jctl="journalctl -p 3 -xb"

alias rip="expac --timefmt='%Y-%m-%d %T' '%l\t%n %v' | sort | tail -200 | nl"
alias dnf='sudo dnf'
alias nala='sudo nala'
alias pacman='sudo pacman'
alias vim='nvim'
export STARSHIP_CONFIG="/home/$USER/.config/starship/starship.toml"
eval "$(starship init bash)"
BASH

rm "/home/$userChoice/.vimrc"
rm /root/.vimrc
rm /root/.config/nvim/init.vim
rm "/home/$userChoice/.config/nvim/init.vim"
mkdir -p /root/.config/nvim/
mkdir -p "/home/$userChoice/.config/nvim/"
tee "/home/$userChoice/.vimrc" "/home/$userChoice/.config/nvim/init.vim" /root/.vimrc /root/.config/nvim/init.vim > /dev/null <<VIM
set number
syntax on

set tabstop=4
set shiftwidth=4
set expandtab
set mouse=a
colorscheme habamax
highlight Normal guibg=NONE ctermbg=NONE

" Keybinds
map <F2> :wq<CR>
map <F5> :q!<CR> 
VIM

PS3="Which would you like to install, KDE, or GNOME? GNOME is more of a macOS style, while KDE looks more like Windows.
"
options=("KDE" "GNOME" "Neither")
select opt in "${options[@]}"
do
    case $opt in
        "GNOME")
            pacman -S gnome gdm ptyxis eog --noconfirm
            systemctl enable gdm
            ;;
        "KDE")
            pacman -S plasma sddm discover kate konsole dolphin libcec plasma-bigscreen --noconfirm
            systemctl enable sddm
            ;;
        "Neither")
            break
            ;;
        *)
            echo "Invalid Option: $REPLY"
            ;;
        esac
    done


echo
echo "========================================"
echo " Arch installation configuration done!"
echo "========================================"
echo

CHROOT_SCRIPT

chmod +x /mnt/root/chroot-install.sh

echo
echo "Running post-install configuration..."
echo

arch-chroot /mnt /root/chroot-install.sh

rm /mnt/root/chroot-install.sh

echo
echo "========================================"
echo " Installation complete!"
echo "========================================"
echo
echo "You can now reboot into your new Arch installation."
echo

sleep 3

