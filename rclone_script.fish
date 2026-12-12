# ===========================================================================
# Note di versione 3.5.3 - interventi effettuati
# ---------------------------------------------------------------------------
# - stato mutabile (log_level, lifespan, inhibit_cmd) convertito da globale
#   a locale nella funzione rclone_script
# - esegui_rclone definita dopo il parsing degli argomenti ed eredita tali
#   valori con --inherit-variable (le funzioni annidate non vedono le locali
#   del chiamante, e --inherit-variable cattura il valore al momento della
#   definizione)
# - restano globali solo i valori costanti per l'esecuzione (versione, colori,
#   percorsi, configurazione)
# - build revision aggiornata a 20261212353
# ===========================================================================
# Note di versione 3.5.2 - interventi effettuati
# ---------------------------------------------------------------------------
# - inibizione di sospensione/ibernazione durante le operazioni rclone tramite
#   systemd-inhibit (--what=sleep:idle), attiva solo se il comando è disponibile
# - nuovo flag --no-inhibit per disattivarla
# ===========================================================================
# Note di versione 3.5.1 - interventi effettuati
# ---------------------------------------------------------------------------
# - dedupe: aggiunto $dryrunonoff; ora rispetta il dry-run (prima rinominava
#   i duplicati sul remoto anche con --dry-run attivo)
# - caso drive: corretto l'ordine degli argomenti, ora
#   --compare modtime,size,checksum --conflict-resolve newer
# - warn/error: corrette le variabili colore concatenate
#   ($colour_orangeAvviso / $colour_redErrore non esistevano)
# - file filtri mancante: aggiunto "return 1" per interrompere l'esecuzione
# - auto-update: download validato prima dell'installazione; rimosso "exec",
#   quindi la sessione/terminale non si chiude più e gli argomenti originali
#   vengono preservati al riavvio dello script
# - pulizia log: usato -mtime +30 al posto di -atime +30
# - percorsi quotati dove possono contenere spazi
# ===========================================================================
function rclone_script
    # --- Variabili di Versione ---
    set -g script_version "3.5.3"
    #                     ⡤⠤⠤⢤⡤⢤⡤⢤⡤⠤⢤ AAAAMMGGVVV
    set -g build_revision 20261212353


    # --- Colori e Stili ---
    set -g colour_green (set_color 61bb46)
    set -g colour_yellow (set_color f5d300)
    set -g colour_orange (set_color f7941d)
    set -g colour_red (set_color e21f26)
    set -g colour_purple (set_color 973999)
    set -g colour_blue (set_color 009cdc)
    set -g style_bold (set_color --bold)
    set -g style_italic (set_color --italics)
    set -g style_reset (set_color normal)

    # --- Percorsi e Configurazione ---
    set -g install_path "$HOME/.config/rclone_script"
    set -g log_filename (date +%F)"_log_rclone_"$build_revision".log"
    set -g log_file_full_path "$install_path/$log_filename"
    set -g filter_config "$install_path/config_files/rclone_script_filter_config_$hostname.conf" # v. 3.4.1 change config file with hostname
    set -g git_update_url "https://raw.githubusercontent.com/manuelbalbi/rclone_script/refs/heads/main/rclone_script.fish"
    set -g script_path (functions --details rclone_script)

    # --- Variabili di livello di servizio (locali da v. 3.5.3)
    set -l log_level --log-level INFO # set default log level INFO
    set -l lifespan --max-age 90y # set default lifespan = 90 years

    # --- Funzioni di Sistema ---

    function update_check # v. 3.2.0, rework v. 3.5.1: no exec, keeps the terminal session open
        set -l script_args $argv # v. 3.5.1: preserve the original command line options
        info "Verifica aggiornamento..."
        set -l remote_rev (curl -sL $git_update_url | string match -r -g 'build_revision\s+(\d+)') # v. 3.2.0
        info "Versione rilevata su GitHub: $remote_rev"
        if test -n "$remote_rev"; and test "$remote_rev" -gt "$build_revision"
            warn "Aggiornamento alla build $remote_rev in corso..."
            curl -fsSL $git_update_url -o "$script_path.tmp"
            # v. 3.5.1: installa solo se il download è un vero script rclone_script
            if test $status -eq 0; and test -s "$script_path.tmp"; and grep -q '^function rclone_script' "$script_path.tmp"; and grep -q 'build_revision' "$script_path.tmp"
                mv "$script_path.tmp" "$script_path"
                # v. 3.5.1: reload the updated function and run it again in the current session
                if test -f "$script_path"
                    source "$script_path"
                    if test $status -eq 0
                        rclone_script $script_args
                        return 0
                    end
                end
                warn "Ricarica dello script non riuscita, aggiornamento non applicato."
            else
                rm -f "$script_path.tmp"
                warn "Download non valido, aggiornamento annullato."
            end
        end
        return 1
    end

    function cleanup
        tput csr 0 (math (tput lines) - 1)
        if test $status -ne 0 -a $status -ne 143 # 143 è SIGTERM
            echo -e "\n$colour_red--- Errore Script: Output Log ---$style_reset"
            test -f "$log_file_full_path"; and cat "$log_file_full_path"
        end
        clear
    end

    function info
        echo -e "$colour_yellow==>$style_reset $style_italic$argv[1]$style_reset"
        printf "%s %s %-6s: %s\n" (date +%Y-%m-%d) (date +%H:%M:%S) INFO "$argv[1]" >>"$log_file_full_path"
    end

    function warn
        echo -e "$colour_orange""Avviso:"$style_reset" $argv[1]"
        printf "%s %s %-6s: %s\n" (date +%Y-%m-%d) (date +%H:%M:%S) AVVISO "$argv[1]" >>"$log_file_full_path"
    end

    function error
        echo -e "$colour_red""Errore:"$style_reset" $argv[1]" >&2
        printf "%s %s %-6s: %s\n" (date +%Y-%m-%d) (date +%H:%M:%S) ERRORE "$argv[1]" >>"$log_file_full_path"
        return 1
    end

    function start_log # introdotto v. 3.2.0, modificato v. 3.3.0
        set -l stringa_padding "*"
        set -l larghezza_finestra_terminale (tput cols) # v. 3.3.1
        set -l larghezza_padding (string length $stringa_padding)
        set -l larghezza_totale (math "$larghezza_finestra_terminale - 4") # la lunghezza iniziale della string nella funzione "info" è di 4 caratteri, corretto in v. 3.3.1
        set -l larghezza_interna (math "$larghezza_totale - 2 * $larghezza_padding") # v. 3.3.1

        set -l stringa_apertura_chiusura (string repeat -n $larghezza_totale "$stringa_padding")
        set -l testo_base "Avvio script v. $script_version build $build_revision."
        set -l stringa_centrata $stringa_padding(string pad -C -w $larghezza_interna "$testo_base")$stringa_padding

        info $stringa_apertura_chiusura
        info $stringa_centrata
        info $stringa_apertura_chiusura
    end

    function banner_function
        clear
        tput csr 9 (math (tput lines) - 1)
        tput cup 0 0
        printf '\033[?7l' # Disabilita line wrap
        figlet -cf script "rclone script 3" | lolcat
        set_color blue
        figlet -rf term "di Manuel Balbi - v. $script_version build $build_revision"
        set_color normal
        printf '\033[?7h' # Riabilita line wrap
        tput cup 9 0
    end

    # --- Core dello Script ---
    # argparsing arguments, modified by v. 3.2.0 / added "info" and "progress" in 3.3.2 as boolean values with -x flag
    argparse -x d,i,p 'd/debug' 'i/info' 'p/progress' 'h/help' 'n/no-dry-run' 'r/resync' 't/time=' 'no-inhibit' -- $argv
    or return 1

    # argparse help value
    if set -ql _flag_help
        echo "Usage: rclone_script [OPTIONS]

Options:
-h, --help        Show this help message
-d, --debug       Set DEBUG verbosity in rclone
-i, --info        Set INFO verbosity in rclone
-r, --resync      Set resync on bisync in rclone
-t, --time=VALUE  Set max life of files (e.g., -t 90d or --time=1y default is 90 years)
-n, --no-dry-run  Run the script without dry-run safety
-p, --progress    Show progress instead of DEBUG or INFO verbosity
--no-inhibit      Disable sleep/hibernate inhibition during rclone"

        return 1
    end
    
    # argparse progress v. 3.3.2
    set -ql _flag_progress; and set log_level --progress

    # argparse debug with --log-level attribute v. 3.2.0
    set -ql _flag_debug; and set log_level --log-level DEBUG

    # argparse info with --log-level attribute v. 3.3.2
    set -ql _flag_info; and set log_level --log-level INFO

    # argparse lifespan with --max-age (default set by lifespan variable) - v. 3.2.0
    if set -ql _flag_time
        set lifespan --max-age $_flag_time[-1] # lifespan set by argparsing, fixed in v. 3.2.3 (local since v. 3.5.3)
    end

    banner_function
    start_log # v. 3.2.0

    # v. 3.5.1: se lo script è stato aggiornato e rieseguito, interrompe questa esecuzione (vecchia versione)
    if update_check $argv
        return 0
    end

    # Verifica presenza file di configurazione
    if not test -f "$filter_config"
        error "File filtri non trovato in $filter_config"
        return 1
    end

    # Verifica presenza almeno un servizio remoto nella configurazione di rclone
    set remotes (rclone listremotes | string replace -a ':' '')
    if not set -q remotes[1]
        error "Nessun rclone-remote configurato."
        return 1
    end

    # Impostazione flag dai parametri, in automatico imposta dry_args con il valore --dry-run
    set -l dry_args --dry-run
    set -q _flag_no_dry_run; and set dry_args; and info "Modalità dry-run disattivata."

    # Impostazione modo, in automatico imposta la modalità con funzione bisync
    set -l modo bisync
    set -q _flag_resync; and set modo resync; and info "Modalità RESYNC attivata."

    # v. 3.5.2: inibizione sospensione/ibernazione durante le operazioni rclone
    set -l inhibit_cmd
    if not set -q _flag_no_inhibit; and type -q systemd-inhibit
        set inhibit_cmd systemd-inhibit --what=sleep:idle --who=rclone_script --why="bisync rclone in corso" --mode=block
        info "Inibizione sospensione/ibernazione attiva (systemd-inhibit)."
    end

    # --- Logica di Sincronizzazione ---
    # v. 3.5.3: definita qui, dopo il parsing, perché --inherit-variable cattura
    # i valori al momento della definizione: log_level, lifespan e inhibit_cmd
    # devono essere già quelli definitivi.
    function esegui_rclone --inherit-variable log_level --inherit-variable lifespan --inherit-variable inhibit_cmd
        set -l modo $argv[1] # serivce "bisync" or "resync"
        set -l rclone_remote $argv[2] # remote serivce
        set -l dryrunonoff $argv[3] # dry-run parsing

        set -l cmd_type (rclone config show $rclone_remote | grep "^type =" | string split " " -f3)
        info "Esecuzione $modo su $rclone_remote (tipo di servizio remoto $cmd_type)..."

        # v. 3.5.2: prefisso inibitore (se attivo) per le operazioni lunghe.
        # "rclone" resta sempre il primo elemento: in fish una variabile vuota
        # in testa al comando farebbe fallire l'espansione.
        set -l run_cmd rclone
        set -q inhibit_cmd[1]; and set run_cmd $inhibit_cmd rclone

        set -l base_args $dryrunonoff --contimeout 1m --low-level-retries 10 --force --metadata --max-lock 2m --filter-from "$filter_config"
        set -a base_args $log_level $lifespan

        switch $modo
            case resync
                set -a base_args --resync --resync-mode newer
            case bisync
                set -a base_args --resilient --recover
        end

        switch $cmd_type
            case onedrive
                # v. 3.4.0 introduzione dedupe
                $run_cmd dedupe "$rclone_remote:/" --dedupe-mode rename $dryrunonoff 2>&1 | tee -a $log_file_full_path
                set -a base_args --transfers 1 --onedrive-chunk-size 128000Ki --onedrive-av-override --fast-list --onedrive-delta --compare modtime,size,checksum --conflict-resolve newer
            case drive
                # v. 3.4.0 introduzione dedupe
                $run_cmd dedupe "$rclone_remote:/" --dedupe-mode rename $dryrunonoff 2>&1 | tee -a $log_file_full_path
                set -a base_args --drive-skip-checksum-gphotos --drive-skip-gdocs --compare modtime,size,checksum --conflict-resolve newer
            case iclouddrive # v. 3.0.3 disable HTTP2 for iCloud Drive
                set -a base_args --disable-http2 --conflict-resolve newer --ignore-listing-checksum
            case mega # v. 3.2.2
                # v. 3.4.0 introduzione dedupe
                $run_cmd dedupe "$rclone_remote:/" --dedupe-mode rename $dryrunonoff 2>&1 | tee -a $log_file_full_path
                set -a base_args --size-only --mega-use-https --conflict-resolve path1
            case '*' # v. 3.0.1 minor fix
                set -a base_args --compare modtime,size --conflict-resolve newer
        end

        # v. 3.0.3 razionalizazione script
        $run_cmd bisync "$HOME/" "$rclone_remote:/" $base_args 2>&1 | tee -a $log_file_full_path
    end

    # Ciclo sui remoti
    for remote in $remotes
        esegui_rclone $modo $remote $dry_args
    end

    info "Operazione completata."

    # Controllo se chiudere la finestra (SID check alternativo per Fish)
    if test (ps -o ppid= -p %self | string trim) -eq 1
        echo -e "$colour_redÈ possibile chiudere la finestra.$style_reset"
        cat $log_file_full_path
    end

    cleanup

    cat $log_file_full_path # v. 3.0.2 cat log file after cleanup

    # log cleanup, v. 3.4.2 (mtime since v. 3.5.1: reading logs updates atime)
    find "$install_path/" -mtime +30 -name '*.log' -delete

end
