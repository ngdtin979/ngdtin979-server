.intel_syntax noprefix
.include "syscalls.inc"
.section .rodata
pid_file_path: .asciz "/run/ngdtin979-server.pid"
dev_null_path: .asciz "/dev/null"
arg_stop: .asciz "stop"
arg_version: .asciz "--version"
msg_version: .ascii "ngdtin979-server 1.0.0 (x86_64 static ELF64, author: ngdtin979-)\n"
.equ msg_version_len, . - msg_version
msg_need_root: .ascii "Error: ngdtin979-server must run as root (uid 0).\n"
.equ msg_need_root_len, . - msg_need_root
msg_bind_fail: .ascii "Error: failed to bind 0.0.0.0:5556.\n"
.equ msg_bind_fail_len, . - msg_bind_fail
msg_stopped: .ascii "ngdtin979-server stopped.\n"
.equ msg_stopped_len, . - msg_stopped
msg_not_running: .ascii "ngdtin979-server is not running.\n"
.equ msg_not_running_len, . - msg_not_running
hdr_banner1: .ascii "ngdtin979-server started (PID: "
.equ hdr_banner1_len, . - hdr_banner1
hdr_banner2: .ascii ")\nListen: http://0.0.0.0:5556\nTOTP Key: "
.equ hdr_banner2_len, . - hdr_banner2
hdr_banner3: .ascii "\nTOTP URI: otpauth://totp/ngdtin979-server:root?secret="
.equ hdr_banner3_len, . - hdr_banner3
hdr_banner4: .ascii "&issuer=ngdtin979-server\n"
.equ hdr_banner4_len, . - hdr_banner4
route_root: .asciz "/"
route_login: .asciz "/api/login"
route_session: .asciz "/api/session"
route_logout: .asciz "/api/logout"
route_shutdown: .asciz "/api/shutdown"
route_overview: .asciz "/api/overview"
route_procs: .asciz "/api/procs"
route_proc_sig: .asciz "/api/proc/signal"
route_services: .asciz "/api/services"
route_logs: .asciz "/api/logs"
route_network: .asciz "/api/network"
route_fs_list: .asciz "/api/fs/list"
route_fs_read: .asciz "/api/fs/read"
route_fs_write: .asciz "/api/fs/write"
route_exec: .asciz "/api/exec"
json_key_code: .asciz "\"code\""
json_unauth: .ascii "{\"error\":\"unauthorized\"}"
.equ json_unauth_len, . - json_unauth
json_bad_csrf: .ascii "{\"error\":\"invalid_csrf\"}"
.equ json_bad_csrf_len, . - json_bad_csrf
json_bad_code: .ascii "{\"error\":\"invalid_code\"}"
.equ json_bad_code_len, . - json_bad_code
json_locked: .ascii "{\"error\":\"too_many_attempts\"}"
.equ json_locked_len, . - json_locked
json_not_found: .ascii "{\"error\":\"not_found\"}"
.equ json_not_found_len, . - json_not_found
json_ok: .ascii "{\"ok\":true}"
.equ json_ok_len, . - json_ok
json_csrf1: .ascii "{\"ok\":true,\"csrf\":\""
.equ json_csrf1_len, . - json_csrf1
json_sess1: .ascii "{\"csrf\":\""
.equ json_sess1_len, . - json_sess1
json_qend: .ascii "\"}"
.equ json_qend_len, . - json_qend
.section .bss
.align 8
daemon_stop_flag: .space 4
listen_fd: .space 4
epoll_fd: .space 4
.align 16
req_buf: .space MAX_REQ_SIZE
resp_buf: .space MAX_RESP_SIZE
req_meta: .space 128
code_buf: .space 32
sid_out: .space 65
csrf_out: .space 65
pid_ascii: .space 32
.section .text
.global _start
.extern hw_fill_random
.extern base32_encode_20
.extern totp_verify_and_lock
.extern session_create
.extern session_validate
.extern session_destroy
.extern zero_all_secrets
.extern secret_region_start
.extern secret_region_end
.extern totp_secret_raw
.extern totp_secret_b32
.extern active_csrf_ptr
.extern str_eq
.extern buf_append_bytes
.extern buf_append_cstr
.extern buf_append_u64
.extern http_parse_request
.extern http_parse_content_length
.extern http_send_response
.extern json_get_string
.extern api_overview
.extern api_procs
.extern api_proc_signal
.extern api_services
.extern api_logs
.extern api_network
.extern api_fs_list
.extern api_fs_read
.extern api_fs_write
.extern api_exec
.extern ui_login_html
.extern ui_login_html_len
.extern ui_dash_html
.extern ui_dash_html_len
sig_restorer:
    mov eax, SYS_RT_SIGRETURN
    syscall
sig_term_handler:
    mov dword ptr [rip + daemon_stop_flag], 1
    ret
install_signals:
    sub rsp, 32
    mov qword ptr [rsp], 1
    mov qword ptr [rsp + 8], SA_RESTORER
    lea rax, [rip + sig_restorer]
    mov [rsp + 16], rax
    mov qword ptr [rsp + 24], 0
    mov eax, SYS_RT_SIGACTION
    mov edi, SIGPIPE
    mov rsi, rsp
    xor edx, edx
    mov r10d, 8
    syscall
    lea rax, [rip + sig_term_handler]
    mov [rsp], rax
    mov eax, SYS_RT_SIGACTION
    mov edi, SIGTERM
    mov rsi, rsp
    xor edx, edx
    mov r10d, 8
    syscall
    mov eax, SYS_RT_SIGACTION
    mov edi, SIGINT
    mov rsi, rsp
    xor edx, edx
    mov r10d, 8
    syscall
    add rsp, 32
    ret
handle_stop_cmd:
    sub rsp, 32
    mov eax, SYS_OPENAT
    mov edi, AT_FDCWD
    lea rsi, [rip + pid_file_path]
    xor edx, edx
    xor r10d, r10d
    syscall
    test rax, rax
    js .Lhs_not_run
    mov ebx, eax
    mov eax, SYS_READ
    mov edi, ebx
    mov rsi, rsp
    mov edx, 31
    syscall
    mov byte ptr [rsp + rax], 0
    mov eax, SYS_CLOSE
    mov edi, ebx
    syscall
    xor eax, eax
    xor ecx, ecx
.Lhs_parse:
    movzx edx, byte ptr [rsp + rcx]
    sub edx, '0'
    cmp edx, 9
    ja .Lhs_kill
    imul rax, rax, 10
    add rax, rdx
    inc ecx
    jmp .Lhs_parse
.Lhs_kill:
    test rax, rax
    jle .Lhs_not_run
    mov edi, eax
    mov esi, SIGTERM
    mov eax, SYS_KILL
    syscall
    test rax, rax
    js .Lhs_not_run
    mov eax, SYS_WRITE
    mov edi, 1
    lea rsi, [rip + msg_stopped]
    mov edx, msg_stopped_len
    syscall
    xor edi, edi
    mov eax, SYS_EXIT
    syscall
.Lhs_not_run:
    mov eax, SYS_WRITE
    mov edi, 1
    lea rsi, [rip + msg_not_running]
    mov edx, msg_not_running_len
    syscall
    mov edi, 1
    mov eax, SYS_EXIT
    syscall
handle_client:
    push rbx
    push r12
    push r13
    push r14
    mov r12d, edi
    mov r13d, esi
    sub rsp, 16
    mov qword ptr [rsp], 5
    mov qword ptr [rsp + 8], 0
    mov eax, SYS_SETSOCKOPT
    mov edi, r12d
    mov esi, SOL_SOCKET
    mov edx, SO_RCVTIMEO
    mov r10, rsp
    mov r8d, 16
    syscall
    mov eax, SYS_SETSOCKOPT
    mov edi, r12d
    mov esi, SOL_SOCKET
    mov edx, SO_SNDTIMEO
    mov r10, rsp
    mov r8d, 16
    syscall
    add rsp, 16
    xor r14d, r14d
    xor r15d, r15d
.Lhc_read_more:
    mov eax, SYS_READ
    mov edi, r12d
    lea rsi, [rip + req_buf]
    add rsi, r14
    mov edx, MAX_REQ_SIZE - 1
    sub edx, r14d
    jle .Lhc_read_done
    syscall
    test rax, rax
    jle .Lhc_read_done
    add r14, rax
    lea rdi, [rip + req_buf]
    mov byte ptr [rdi + r14], 0
    cmp r14, 4
    jb .Lhc_read_more
    test r15, r15
    jnz .Lhc_chk_body_len
    xor ecx, ecx
    mov r8, r14
    sub r8, 3
.Lhc_find_eoh:
    cmp dword ptr [rdi + rcx], 0x0A0D0A0D
    je .Lhc_found_eoh
    inc rcx
    cmp rcx, r8
    jb .Lhc_find_eoh
    jmp .Lhc_read_more
.Lhc_found_eoh:
    lea r15, [rcx + 4]
    push r15
    mov rsi, rcx
    call http_parse_content_length
    pop r15
    add r15, rax
.Lhc_chk_body_len:
    cmp r14, r15
    jb .Lhc_read_more
.Lhc_read_done:
    test r14, r14
    jle .Lhc_close
    lea rdi, [rip + req_buf]
    mov rsi, r14
    lea rdx, [rip + req_meta]
    call http_parse_request
    test eax, eax
    jz .Lhc_close
    mov r14, [rip + req_meta + 8]
    mov rdi, r14
    lea rsi, [rip + route_login]
    call str_eq
    test eax, eax
    jnz .Lhc_login
    xor ecx, ecx
    cmp dword ptr [rip + req_meta], 2
    jne .Lhc_do_val
    mov ecx, 1
.Lhc_do_val:
    mov rdi, [rip + req_meta + 24]
    mov esi, r13d
    mov rdx, [rip + req_meta + 32]
    call session_validate
    mov ebx, eax
    mov rdi, r14
    lea rsi, [rip + route_root]
    call str_eq
    test eax, eax
    jz .Lhc_chk_auth
    cmp ebx, 1
    jne .Lhc_send_login_ui
    mov edi, r12d
    mov esi, 201
    lea rdx, [rip + ui_dash_html]
    mov rcx, [rip + ui_dash_html_len]
    xor r8d, r8d
    call http_send_response
    jmp .Lhc_close
.Lhc_send_login_ui:
    mov edi, r12d
    mov esi, 201
    lea rdx, [rip + ui_login_html]
    mov rcx, [rip + ui_login_html_len]
    xor r8d, r8d
    call http_send_response
    jmp .Lhc_close
.Lhc_chk_auth:
    cmp ebx, 1
    je .Lhc_authed
    cmp ebx, 2
    je .Lhc_bad_csrf
    mov edi, r12d
    mov esi, 401
    lea rdx, [rip + json_unauth]
    mov ecx, json_unauth_len
    xor r8d, r8d
    call http_send_response
    jmp .Lhc_close
.Lhc_bad_csrf:
    mov edi, r12d
    mov esi, 403
    lea rdx, [rip + json_bad_csrf]
    mov ecx, json_bad_csrf_len
    xor r8d, r8d
    call http_send_response
    jmp .Lhc_close
.Lhc_login:
    mov rdi, [rip + req_meta + 40]
    lea rsi, [rip + json_key_code]
    lea rdx, [rip + code_buf]
    call json_get_string
    cmp rax, 6
    je .Lhc_login_verify
    mov byte ptr [rip + code_buf], 0
.Lhc_login_verify:
    lea rdi, [rip + code_buf]
    mov esi, r13d
    call totp_verify_and_lock
    test eax, eax
    jz .Lhc_login_ok
    cmp eax, 2
    je .Lhc_login_locked
.Lhc_login_bad:
    mov edi, r12d
    mov esi, 401
    lea rdx, [rip + json_bad_code]
    mov ecx, json_bad_code_len
    xor r8d, r8d
    call http_send_response
    jmp .Lhc_close
.Lhc_login_locked:
    mov edi, r12d
    mov esi, 429
    lea rdx, [rip + json_locked]
    mov ecx, json_locked_len
    xor r8d, r8d
    call http_send_response
    jmp .Lhc_close
.Lhc_login_ok:
    mov edi, r13d
    lea rsi, [rip + sid_out]
    lea rdx, [rip + csrf_out]
    call session_create
    lea rdi, [rip + resp_buf]
    lea rsi, [rip + json_csrf1]
    mov edx, json_csrf1_len
    call buf_append_bytes
    mov rdi, rax
    lea rsi, [rip + csrf_out]
    mov edx, 64
    call buf_append_bytes
    mov rdi, rax
    lea rsi, [rip + json_qend]
    mov edx, json_qend_len
    call buf_append_bytes
    lea rcx, [rip + resp_buf]
    sub rax, rcx
    mov rcx, rax
    mov edi, r12d
    mov esi, 200
    lea rdx, [rip + resp_buf]
    lea r8, [rip + sid_out]
    call http_send_response
    jmp .Lhc_close
.Lhc_authed:
    mov rdi, r14
    lea rsi, [rip + route_session]
    call str_eq
    test eax, eax
    jz .Lhc_chk_logout
    lea rdi, [rip + resp_buf]
    lea rsi, [rip + json_sess1]
    mov edx, json_sess1_len
    call buf_append_bytes
    mov rdi, rax
    mov rsi, [rip + active_csrf_ptr]
    mov edx, 64
    call buf_append_bytes
    mov rdi, rax
    lea rsi, [rip + json_qend]
    mov edx, json_qend_len
    call buf_append_bytes
    lea rcx, [rip + resp_buf]
    sub rax, rcx
    jmp .Lhc_send_200_buf
.Lhc_chk_logout:
    mov rdi, r14
    lea rsi, [rip + route_logout]
    call str_eq
    test eax, eax
    jz .Lhc_chk_shutdown
    mov rdi, [rip + req_meta + 24]
    call session_destroy
    mov edi, r12d
    mov esi, 200
    lea rdx, [rip + json_ok]
    mov ecx, json_ok_len
    mov r8d, 1
    call http_send_response
    jmp .Lhc_close
.Lhc_chk_shutdown:
    mov rdi, r14
    lea rsi, [rip + route_shutdown]
    call str_eq
    test eax, eax
    jz .Lhc_chk_ov
    mov dword ptr [rip + daemon_stop_flag], 1
    mov edi, r12d
    mov esi, 200
    lea rdx, [rip + json_ok]
    mov ecx, json_ok_len
    mov r8d, 1
    call http_send_response
    jmp .Lhc_close
.Lhc_chk_ov:
    mov rdi, r14
    lea rsi, [rip + route_overview]
    call str_eq
    test eax, eax
    jz .Lhc_chk_pr
    lea rdi, [rip + resp_buf]
    call api_overview
    jmp .Lhc_send_200_buf
.Lhc_chk_pr:
    mov rdi, r14
    lea rsi, [rip + route_procs]
    call str_eq
    test eax, eax
    jz .Lhc_chk_psig
    lea rdi, [rip + resp_buf]
    call api_procs
    jmp .Lhc_send_200_buf
.Lhc_chk_psig:
    mov rdi, r14
    lea rsi, [rip + route_proc_sig]
    call str_eq
    test eax, eax
    jz .Lhc_chk_sv
    lea rdi, [rip + resp_buf]
    mov rsi, [rip + req_meta + 40]
    call api_proc_signal
    jmp .Lhc_send_200_buf
.Lhc_chk_sv:
    mov rdi, r14
    lea rsi, [rip + route_services]
    call str_eq
    test eax, eax
    jz .Lhc_chk_lg
    lea rdi, [rip + resp_buf]
    call api_services
    jmp .Lhc_send_200_buf
.Lhc_chk_lg:
    mov rdi, r14
    lea rsi, [rip + route_logs]
    call str_eq
    test eax, eax
    jz .Lhc_chk_nw
    lea rdi, [rip + resp_buf]
    call api_logs
    jmp .Lhc_send_200_buf
.Lhc_chk_nw:
    mov rdi, r14
    lea rsi, [rip + route_network]
    call str_eq
    test eax, eax
    jz .Lhc_chk_fsl
    lea rdi, [rip + resp_buf]
    call api_network
    jmp .Lhc_send_200_buf
.Lhc_chk_fsl:
    mov rdi, r14
    lea rsi, [rip + route_fs_list]
    call str_eq
    test eax, eax
    jz .Lhc_chk_fsr
    lea rdi, [rip + resp_buf]
    mov rsi, [rip + req_meta + 40]
    call api_fs_list
    jmp .Lhc_send_200_buf
.Lhc_chk_fsr:
    mov rdi, r14
    lea rsi, [rip + route_fs_read]
    call str_eq
    test eax, eax
    jz .Lhc_chk_fsw
    lea rdi, [rip + resp_buf]
    mov rsi, [rip + req_meta + 40]
    call api_fs_read
    jmp .Lhc_send_200_buf
.Lhc_chk_fsw:
    mov rdi, r14
    lea rsi, [rip + route_fs_write]
    call str_eq
    test eax, eax
    jz .Lhc_chk_exec
    lea rdi, [rip + resp_buf]
    mov rsi, [rip + req_meta + 40]
    call api_fs_write
    jmp .Lhc_send_200_buf
.Lhc_chk_exec:
    mov rdi, r14
    lea rsi, [rip + route_exec]
    call str_eq
    test eax, eax
    jz .Lhc_404
    lea rdi, [rip + resp_buf]
    mov rsi, [rip + req_meta + 40]
    call api_exec
.Lhc_send_200_buf:
    mov rcx, rax
    mov edi, r12d
    mov esi, 200
    lea rdx, [rip + resp_buf]
    xor r8d, r8d
    call http_send_response
    jmp .Lhc_close
.Lhc_404:
    mov edi, r12d
    mov esi, 404
    lea rdx, [rip + json_not_found]
    mov ecx, json_not_found_len
    xor r8d, r8d
    call http_send_response
.Lhc_close:
    mov eax, SYS_CLOSE
    mov edi, r12d
    syscall
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
_start:
    mov rdi, [rsp]
    cmp rdi, 2
    jb .Lno_args
    mov rbx, [rsp + 16]
    mov rdi, rbx
    lea rsi, [rip + arg_version]
    call str_eq
    test eax, eax
    jz .Lchk_stop_arg
    mov eax, SYS_WRITE
    mov edi, 1
    lea rsi, [rip + msg_version]
    mov edx, msg_version_len
    syscall
    xor edi, edi
    mov eax, SYS_EXIT
    syscall
.Lchk_stop_arg:
    mov rdi, rbx
    lea rsi, [rip + arg_stop]
    call str_eq
    test eax, eax
    jnz handle_stop_cmd
.Lno_args:
    mov eax, SYS_GETUID
    syscall
    test eax, eax
    jz .Lis_root
    mov eax, SYS_WRITE
    mov edi, 2
    lea rsi, [rip + msg_need_root]
    mov edx, msg_need_root_len
    syscall
    mov edi, 1
    mov eax, SYS_EXIT
    syscall
.Lis_root:
    mov eax, SYS_PRCTL
    mov edi, PR_SET_DUMPABLE
    xor esi, esi
    xor edx, edx
    xor r10d, r10d
    xor r8d, r8d
    syscall
    call install_signals
    mov eax, SYS_SOCKET
    mov edi, AF_INET
    mov esi, SOCK_STREAM | SOCK_CLOEXEC
    xor edx, edx
    syscall
    test rax, rax
    js .Lbind_err
    mov [rip + listen_fd], eax
    sub rsp, 32
    mov dword ptr [rsp], 1
    mov eax, SYS_SETSOCKOPT
    mov edi, [rip + listen_fd]
    mov esi, SOL_SOCKET
    mov edx, SO_REUSEADDR
    mov r10, rsp
    mov r8d, 4
    syscall
    mov word ptr [rsp], AF_INET
    mov word ptr [rsp + 2], PORT_5556_NET
    mov dword ptr [rsp + 4], 0
    mov qword ptr [rsp + 8], 0
    mov eax, SYS_BIND
    mov edi, [rip + listen_fd]
    mov rsi, rsp
    mov edx, 16
    syscall
    add rsp, 32
    test rax, rax
    js .Lbind_err
    mov eax, SYS_LISTEN
    mov edi, [rip + listen_fd]
    mov esi, 128
    syscall
    test rax, rax
    js .Lbind_err
    lea rdi, [rip + totp_secret_raw]
    mov esi, 20
    call hw_fill_random
    lea rdi, [rip + totp_secret_raw]
    lea rsi, [rip + totp_secret_b32]
    call base32_encode_20
    lea rdi, [rip + secret_region_start]
    lea rsi, [rip + secret_region_end]
    sub rsi, rdi
    mov eax, SYS_MLOCK
    syscall
    sub rsp, 16
    mov eax, SYS_PIPE2
    mov rdi, rsp
    mov esi, O_CLOEXEC
    syscall
    mov r12d, [rsp]
    mov r13d, [rsp + 4]
    add rsp, 16
    mov eax, SYS_FORK
    syscall
    test rax, rax
    js .Lbind_err
    jz .Ldaemon_child
    mov eax, SYS_CLOSE
    mov edi, r13d
    syscall
    mov eax, SYS_CLOSE
    mov edi, [rip + listen_fd]
    syscall
    sub rsp, 16
    mov eax, SYS_READ
    mov edi, r12d
    mov rsi, rsp
    mov edx, 8
    syscall
    mov r14, [rsp]
    add rsp, 16
    mov eax, SYS_CLOSE
    mov edi, r12d
    syscall
    lea rdi, [rip + resp_buf]
    lea rsi, [rip + hdr_banner1]
    mov edx, hdr_banner1_len
    call buf_append_bytes
    mov rdi, rax
    mov rsi, r14
    call buf_append_u64
    mov rdi, rax
    lea rsi, [rip + hdr_banner2]
    mov edx, hdr_banner2_len
    call buf_append_bytes
    mov rdi, rax
    lea rsi, [rip + totp_secret_b32]
    mov edx, 32
    call buf_append_bytes
    mov rdi, rax
    lea rsi, [rip + hdr_banner3]
    mov edx, hdr_banner3_len
    call buf_append_bytes
    mov rdi, rax
    lea rsi, [rip + totp_secret_b32]
    mov edx, 32
    call buf_append_bytes
    mov rdi, rax
    lea rsi, [rip + hdr_banner4]
    mov edx, hdr_banner4_len
    call buf_append_bytes
    mov rdx, rax
    lea rsi, [rip + resp_buf]
    sub rdx, rsi
    mov eax, SYS_WRITE
    mov edi, 1
    syscall
    call zero_all_secrets
    xor edi, edi
    mov eax, SYS_EXIT
    syscall
.Lbind_err:
    mov eax, SYS_WRITE
    mov edi, 2
    lea rsi, [rip + msg_bind_fail]
    mov edx, msg_bind_fail_len
    syscall
    mov edi, 1
    mov eax, SYS_EXIT
    syscall
.Ldaemon_child:
    mov eax, SYS_CLOSE
    mov edi, r12d
    syscall
    mov eax, SYS_SETSID
    syscall
    mov eax, SYS_CHDIR
    lea rdi, [rip + route_root]
    syscall
    mov eax, SYS_GETPID
    syscall
    mov r14, rax
    lea rdi, [rip + pid_ascii]
    mov rsi, r14
    call buf_append_u64
    mov rbx, rax
    lea rcx, [rip + pid_ascii]
    sub rbx, rcx
    mov eax, SYS_OPENAT
    mov edi, AT_FDCWD
    lea rsi, [rip + pid_file_path]
    mov edx, O_WRONLY | O_CREAT | O_TRUNC
    mov r10d, 0644
    syscall
    test rax, rax
    js .Lskip_pid
    mov r15d, eax
    mov eax, SYS_WRITE
    mov edi, r15d
    lea rsi, [rip + pid_ascii]
    mov rdx, rbx
    syscall
    mov eax, SYS_CLOSE
    mov edi, r15d
    syscall
.Lskip_pid:
    sub rsp, 8
    mov [rsp], r14
    mov eax, SYS_WRITE
    mov edi, r13d
    mov rsi, rsp
    mov edx, 8
    syscall
    add rsp, 8
    mov eax, SYS_CLOSE
    mov edi, r13d
    syscall
    mov eax, SYS_OPENAT
    mov edi, AT_FDCWD
    lea rsi, [rip + dev_null_path]
    mov edx, O_RDWR
    xor r10d, r10d
    syscall
    test rax, rax
    js .Lloop_init
    mov r15d, eax
    mov eax, SYS_DUP2
    mov edi, r15d
    xor esi, esi
    syscall
    mov eax, SYS_DUP2
    mov edi, r15d
    mov esi, 1
    syscall
    mov eax, SYS_DUP2
    mov edi, r15d
    mov esi, 2
    syscall
    cmp r15d, 2
    jbe .Lloop_init
    mov eax, SYS_CLOSE
    mov edi, r15d
    syscall
.Lloop_init:
    mov eax, SYS_EPOLL_CREATE1
    mov edi, O_CLOEXEC
    syscall
    mov [rip + epoll_fd], eax
    sub rsp, 32
    mov dword ptr [rsp], EPOLLIN
    mov eax, [rip + listen_fd]
    mov [rsp + 4], eax
    mov eax, SYS_EPOLL_CTL
    mov edi, [rip + epoll_fd]
    mov esi, EPOLL_CTL_ADD
    mov edx, [rip + listen_fd]
    mov r10, rsp
    syscall
.Laccept_loop:
    cmp dword ptr [rip + daemon_stop_flag], 0
    jne .Ldaemon_exit
    mov eax, SYS_EPOLL_WAIT
    mov edi, [rip + epoll_fd]
    lea rsi, [rsp + 16]
    mov edx, 1
    mov r10d, 1000
    syscall
    cmp eax, 0
    jle .Laccept_loop
    sub rsp, 32
    mov dword ptr [rsp + 16], 16
    mov eax, SYS_ACCEPT4
    mov edi, [rip + listen_fd]
    mov rsi, rsp
    lea rdx, [rsp + 16]
    mov r10d, SOCK_CLOEXEC
    syscall
    mov r8d, eax
    mov r9d, [rsp + 4]
    add rsp, 32
    test r8d, r8d
    js .Laccept_loop
    mov edi, r8d
    mov esi, r9d
    call handle_client
    jmp .Laccept_loop
.Ldaemon_exit:
    mov eax, SYS_UNLINK
    lea rdi, [rip + pid_file_path]
    syscall
    call zero_all_secrets
    xor edi, edi
    mov eax, SYS_EXIT
    syscall
