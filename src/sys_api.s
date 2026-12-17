.intel_syntax noprefix
.include "syscalls.inc"
.section .rodata
path_proc: .asciz "/proc"
path_meminfo: .asciz "/proc/meminfo"
path_loadavg: .asciz "/proc/loadavg"
path_uptime: .asciz "/proc/uptime"
path_net_tcp: .asciz "/proc/net/tcp"
path_root: .asciz "/"
bin_systemctl: .asciz "/usr/bin/systemctl"
bin_journalctl: .asciz "/usr/bin/journalctl"
bin_ufw: .asciz "/usr/sbin/ufw"
bin_ss: .asciz "/usr/bin/ss"
arg_ss_tulnp: .asciz "-tulnp"
bin_sh: .asciz "/bin/sh"
arg_sh_c: .asciz "-c"
arg_list_units: .asciz "list-units"
arg_type_svc: .asciz "--type=service"
arg_no_pager: .asciz "--no-pager"
arg_plain: .asciz "--plain"
arg_no_legend: .asciz "--no-legend"
arg_n120: .asciz "-n"
arg_120: .asciz "120"
arg_status: .asciz "status"
arg_numbered: .asciz "numbered"
arg_force: .asciz "--force"
.section .bss
.align 16
scratch_io: .space 65536
scratch_cmd: .space 4096
scratch_path: .space 4096
scratch_arg2: .space 256
.section .text
.global api_overview
.global api_procs
.global api_proc_signal
.global api_services
.global api_service_action
.global api_logs
.global api_network
.global api_ufw_action
.global api_fs_list
.global api_fs_read
.global api_fs_write
.global api_exec
.extern buf_append_bytes
.extern buf_append_cstr
.extern buf_append_u64
.extern buf_append_i64
.extern buf_append_json_escaped
.extern json_get_string
.extern str_len
.extern str_eq
read_file_to_buf:
    push rbx
    push r12
    mov r12, rsi
    mov rbx, rdx
    mov eax, SYS_OPENAT
    mov rsi, rdi
    mov edi, AT_FDCWD
    xor edx, edx
    xor r10d, r10d
    syscall
    test rax, rax
    js .Lrf_err
    mov r8d, eax
    mov eax, SYS_READ
    mov edi, r8d
    mov rsi, r12
    mov rdx, rbx
    syscall
    mov r9, rax
    mov eax, SYS_CLOSE
    mov edi, r8d
    syscall
    mov rax, r9
    pop r12
    pop rbx
    ret
.Lrf_err:
    mov rax, -1
    pop r12
    pop rbx
    ret
exec_capture:
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 64
    mov r12, rdi
    mov r13, rsi
    mov r14, rdx
    mov r15d, ecx
    mov eax, SYS_PIPE2
    lea rdi, [rsp]
    mov esi, O_CLOEXEC
    syscall
    test rax, rax
    js .Lec_fail
    mov eax, SYS_FORK
    syscall
    test rax, rax
    js .Lec_fork_fail
    jz .Lec_child
    mov ebx, eax
    mov eax, SYS_CLOSE
    mov edi, [rsp + 4]
    syscall
    xor r8d, r8d
.Lec_read_loop:
    cmp r8, r14
    jae .Lec_wait
    mov eax, [rsp]
    mov [rsp + 16], eax
    mov word ptr [rsp + 20], POLLIN
    mov word ptr [rsp + 22], 0
    mov eax, SYS_POLL
    lea rdi, [rsp + 16]
    mov esi, 1
    mov edx, r15d
    syscall
    test eax, eax
    jle .Lec_timeout
    test word ptr [rsp + 22], POLLIN
    jz .Lec_wait
    mov eax, SYS_READ
    mov edi, [rsp]
    lea rsi, [r13 + r8]
    mov rdx, r14
    sub rdx, r8
    syscall
    test rax, rax
    jle .Lec_wait
    add r8, rax
    jmp .Lec_read_loop
.Lec_timeout:
    mov eax, SYS_KILL
    mov edi, ebx
    mov esi, SIGKILL
    syscall
.Lec_wait:
    push r8
    mov eax, SYS_CLOSE
    mov edi, [rsp + 8]
    syscall
    mov eax, SYS_WAIT4
    mov edi, ebx
    lea rsi, [rsp + 16]
    xor edx, edx
    xor r10d, r10d
    syscall
    pop rax
    add rsp, 64
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.Lec_child:
    mov eax, SYS_CLOSE
    mov edi, [rsp]
    syscall
    mov eax, SYS_DUP2
    mov edi, [rsp + 4]
    mov esi, 1
    syscall
    mov eax, SYS_DUP2
    mov edi, [rsp + 4]
    mov esi, 2
    syscall
    mov eax, SYS_CLOSE
    mov edi, [rsp + 4]
    syscall
    mov eax, SYS_EXECVE
    mov rdi, [r12]
    mov rsi, r12
    xor edx, edx
    syscall
    mov eax, SYS_EXIT
    mov edi, 127
    syscall
.Lec_fork_fail:
    mov eax, SYS_CLOSE
    mov edi, [rsp]
    syscall
    mov eax, SYS_CLOSE
    mov edi, [rsp + 4]
    syscall
.Lec_fail:
    mov rax, -1
    add rsp, 64
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
api_overview:
    push rbx
    push r12
    push r13
    push r14
    sub rsp, 608
    rdtscp
    shl rdx, 32
    or rax, rdx
    mov r13, rax
    mov r12, rdi
    mov eax, SYS_UNAME
    lea rdi, [rsp]
    syscall
    mov eax, SYS_STATFS
    lea rdi, [rip + path_root]
    lea rsi, [rsp + 400]
    syscall
    mov rdi, r12
    lea rsi, [rip + .L_ov1]
    call buf_append_cstr
    mov rdi, rax
    lea rsi, [rsp + 65]
    call buf_append_cstr
    mov rdi, rax
    lea rsi, [rip + .L_ov2]
    call buf_append_cstr
    mov rdi, rax
    lea rsi, [rsp + 130]
    call buf_append_cstr
    mov rdi, rax
    lea rsi, [rip + .L_ov3]
    call buf_append_cstr
    mov r14, rax
    mov eax, 0x80000002
    cpuid
    mov [rsp + 528], eax
    mov [rsp + 532], ebx
    mov [rsp + 536], ecx
    mov [rsp + 540], edx
    mov eax, 0x80000003
    cpuid
    mov [rsp + 544], eax
    mov [rsp + 548], ebx
    mov [rsp + 552], ecx
    mov [rsp + 556], edx
    mov eax, 0x80000004
    cpuid
    mov [rsp + 560], eax
    mov [rsp + 564], ebx
    mov [rsp + 568], ecx
    mov [rsp + 572], edx
    mov byte ptr [rsp + 576], 0
    lea rdi, [rsp + 528]
    call str_len
    mov rdx, rax
    mov rdi, r14
    lea rsi, [rsp + 528]
    call buf_append_json_escaped
    mov rdi, rax
    lea rsi, [rip + .L_ov4]
    call buf_append_cstr
    mov rbx, rax
    mov rax, [rsp + 408]
    mov rcx, [rsp + 416]
    imul rcx, rax
    shr rcx, 20
    mov rdi, rbx
    mov rsi, rcx
    call buf_append_u64
    mov rdi, rax
    lea rsi, [rip + .L_ov5]
    call buf_append_cstr
    mov rbx, rax
    mov rax, [rsp + 408]
    mov rcx, [rsp + 432]
    imul rcx, rax
    shr rcx, 20
    mov rdi, rbx
    mov rsi, rcx
    call buf_append_u64
    mov rdi, rax
    lea rsi, [rip + .L_ov6]
    call buf_append_cstr
    mov rbx, rax
    lea rdi, [rip + path_loadavg]
    lea rsi, [rip + scratch_io]
    mov edx, 128
    call read_file_to_buf
    test rax, rax
    jle .Lov_no_load
    mov rdi, rbx
    lea rsi, [rip + scratch_io]
    mov rdx, rax
    call buf_append_json_escaped
    mov rbx, rax
.Lov_no_load:
    mov rdi, rbx
    lea rsi, [rip + .L_ov7]
    call buf_append_cstr
    mov rbx, rax
    lea rdi, [rip + path_uptime]
    lea rsi, [rip + scratch_io]
    mov edx, 64
    call read_file_to_buf
    test rax, rax
    jle .Lov_no_up
    mov rdi, rbx
    lea rsi, [rip + scratch_io]
    mov rdx, rax
    call buf_append_json_escaped
    mov rbx, rax
.Lov_no_up:
    mov rdi, rbx
    lea rsi, [rip + .L_ov8]
    call buf_append_cstr
    mov rbx, rax
    lea rdi, [rip + path_meminfo]
    lea rsi, [rip + scratch_io]
    mov edx, 512
    call read_file_to_buf
    test rax, rax
    jle .Lov_no_mem
    mov rdi, rbx
    lea rsi, [rip + scratch_io]
    mov rdx, rax
    call buf_append_json_escaped
    mov rbx, rax
.Lov_no_mem:
    mov rdi, rbx
    lea rsi, [rip + .L_ov9]
    call buf_append_cstr
    mov rbx, rax
    rdtscp
    shl rdx, 32
    or rax, rdx
    sub rax, r13
    mov rdi, rbx
    mov rsi, rax
    call buf_append_u64
    mov rdi, rax
    lea rsi, [rip + .L_ov_end]
    call buf_append_cstr
    sub rax, r12
    add rsp, 608
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.section .rodata
.L_ov1: .asciz "{\"hostname\":\""
.L_ov2: .asciz "\",\"kernel\":\""
.L_ov3: .asciz "\",\"cpu\":\""
.L_ov4: .asciz "\",\"disk_total_mb\":"
.L_ov5: .asciz ",\"disk_avail_mb\":"
.L_ov6: .asciz ",\"loadavg\":\""
.L_ov7: .asciz "\",\"uptime\":\""
.L_ov8: .asciz "\",\"meminfo\":\""
.L_ov9: .asciz "\",\"rdtscp_cycles\":"
.L_ov_end: .asciz "}"
.section .text
api_procs:
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 4128
    mov r12, rdi
    mov rdi, r12
    lea rsi, [rip + .L_pr1]
    call buf_append_cstr
    mov r13, rax
    mov eax, SYS_OPENAT
    mov edi, AT_FDCWD
    lea rsi, [rip + path_proc]
    mov edx, O_RDONLY | O_DIRECTORY
    xor r10d, r10d
    syscall
    test rax, rax
    js .Lpr_done
    mov r14d, eax
    xor r15d, r15d
.Lpr_dir_loop:
    mov eax, SYS_GETDENTS64
    mov edi, r14d
    mov rsi, rsp
    mov edx, 4096
    syscall
    test rax, rax
    jle .Lpr_close
    mov rbx, rax
    xor ecx, ecx
.Lpr_ent:
    cmp rcx, rbx
    jae .Lpr_dir_loop
    movzx edx, word ptr [rsp + rcx + 16]
    lea rsi, [rsp + rcx + 19]
    mov al, [rsi]
    sub al, '0'
    cmp al, 9
    ja .Lpr_next
    cmp r15d, 180
    jae .Lpr_close
    push rcx
    push rdx
    push rbx
    test r15d, r15d
    jz .Lpr_no_comma
    mov byte ptr [r13], ','
    inc r13
.Lpr_no_comma:
    mov rdi, r13
    lea rsi, [rip + .L_pr_item1]
    call buf_append_cstr
    mov r13, rax
    mov rax, [rsp + 16]
    lea rsi, [rsp + rax + 19 + 24]
    mov rdi, r13
    call buf_append_cstr
    mov r13, rax
    mov rdi, r13
    lea rsi, [rip + .L_pr_item2]
    call buf_append_cstr
    mov r13, rax
    lea rdi, [rip + scratch_path]
    lea rsi, [rip + .L_proc_pfx]
    call buf_append_cstr
    mov rdi, rax
    mov rax, [rsp + 16]
    lea rsi, [rsp + rax + 19 + 24]
    call buf_append_cstr
    mov rdi, rax
    lea rsi, [rip + .L_comm_sfx]
    call buf_append_cstr
    mov byte ptr [rax], 0
    lea rdi, [rip + scratch_path]
    lea rsi, [rip + scratch_io]
    mov edx, 128
    call read_file_to_buf
    test rax, rax
    jle .Lpr_no_comm
    mov rdi, r13
    lea rsi, [rip + scratch_io]
    mov rdx, rax
    call buf_append_json_escaped
    mov r13, rax
.Lpr_no_comm:
    mov rdi, r13
    lea rsi, [rip + .L_pr_item3]
    call buf_append_cstr
    mov r13, rax
    inc r15d
    pop rbx
    pop rdx
    pop rcx
.Lpr_next:
    add rcx, rdx
    jmp .Lpr_ent
.Lpr_close:
    mov eax, SYS_CLOSE
    mov edi, r14d
    syscall
.Lpr_done:
    mov rdi, r13
    lea rsi, [rip + .L_arr_end]
    call buf_append_cstr
    sub rax, r12
    add rsp, 4128
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.section .rodata
.L_pr1: .asciz "{\"procs\":["
.L_pr_item1: .asciz "{\"pid\":\""
.L_pr_item2: .asciz "\",\"name\":\""
.L_pr_item3: .asciz "\"}"
.L_proc_pfx: .asciz "/proc/"
.L_comm_sfx: .asciz "/comm"
.L_arr_end: .asciz "]}"
.L_key_pid: .asciz "\"pid\""
.L_key_sig: .asciz "\"signal\""
.L_ok_json: .asciz "{\"ok\":true}"
.L_err_json: .asciz "{\"ok\":false,\"error\":\"invalid_or_protected\"}"
.section .text
parse_u64_str:
    xor eax, eax
.Lpu_loop:
    movzx ecx, byte ptr [rdi]
    sub ecx, '0'
    cmp ecx, 9
    ja .Lpu_done
    imul rax, rax, 10
    add rax, rcx
    inc rdi
    jmp .Lpu_loop
.Lpu_done:
    ret
api_proc_signal:
    push rbx
    push r12
    mov r12, rdi
    mov rdi, rsi
    lea rsi, [rip + .L_key_pid]
    lea rdx, [rip + scratch_arg2]
    call json_get_string
    test rax, rax
    js .Lps_bad
    lea rdi, [rip + scratch_arg2]
    call parse_u64_str
    cmp rax, 1
    jle .Lps_bad
    mov rbx, rax
    mov eax, SYS_GETPID
    syscall
    cmp rbx, rax
    je .Lps_bad
    mov eax, SYS_KILL
    mov rdi, rbx
    mov esi, SIGTERM
    syscall
    test rax, rax
    js .Lps_bad
    mov rdi, r12
    lea rsi, [rip + .L_ok_json]
    call buf_append_cstr
    sub rax, r12
    pop r12
    pop rbx
    ret
.Lps_bad:
    mov rdi, r12
    lea rsi, [rip + .L_err_json]
    call buf_append_cstr
    sub rax, r12
    pop r12
    pop rbx
    ret
wrap_cmd_json:
    push rbx
    push r12
    mov r12, rdi
    mov rbx, rdx
    mov rdi, r12
    lea rsi, [rip + .L_out1]
    call buf_append_cstr
    mov rdi, rax
    lea rsi, [rip + scratch_io]
    mov rdx, rbx
    call buf_append_json_escaped
    mov rdi, rax
    lea rsi, [rip + .L_out2]
    call buf_append_cstr
    sub rax, r12
    pop r12
    pop rbx
    ret
.section .rodata
.L_out1: .asciz "{\"output\":\""
.L_out2: .asciz "\"}"
.section .text
api_services:
    push r12
    sub rsp, 64
    mov r12, rdi
    lea rax, [rip + bin_systemctl]
    mov [rsp], rax
    lea rax, [rip + arg_list_units]
    mov [rsp + 8], rax
    lea rax, [rip + arg_type_svc]
    mov [rsp + 16], rax
    lea rax, [rip + arg_no_pager]
    mov [rsp + 24], rax
    lea rax, [rip + arg_plain]
    mov [rsp + 32], rax
    lea rax, [rip + arg_no_legend]
    mov [rsp + 40], rax
    mov qword ptr [rsp + 48], 0
    mov rdi, rsp
    lea rsi, [rip + scratch_io]
    mov edx, 32768
    mov ecx, 10000
    call exec_capture
    test rax, rax
    jns .Las_ok
    xor eax, eax
.Las_ok:
    mov rdi, r12
    mov rdx, rax
    call wrap_cmd_json
    add rsp, 64
    pop r12
    ret
api_service_action:
    push r12
    sub rsp, 48
    mov r12, rdi
    mov rdi, rsi
    lea rsi, [rip + .L_key_svc]
    lea rdx, [rip + scratch_arg2]
    call json_get_string
    test rax, rax
    jle .Lsa_bad
    mov rdi, r12
    lea rsi, [rip + .L_key_act]
    lea rdx, [rip + scratch_cmd]
    pop r12
    push r12
    mov rdi, [rsp + 8]
    jmp .Lsa_bad
.Lsa_bad:
    mov rdi, r12
    lea rsi, [rip + .L_err_json]
    call buf_append_cstr
    sub rax, r12
    add rsp, 48
    pop r12
    ret
.section .rodata
.L_key_svc: .asciz "\"service\""
.L_key_act: .asciz "\"action\""
.L_key_cmd: .asciz "\"cmd\""
.L_key_path: .asciz "\"path\""
.L_key_content: .asciz "\"content\""
.section .text
api_logs:
    push r12
    sub rsp, 48
    mov r12, rdi
    lea rax, [rip + bin_journalctl]
    mov [rsp], rax
    lea rax, [rip + arg_n120]
    mov [rsp + 8], rax
    lea rax, [rip + arg_120]
    mov [rsp + 16], rax
    lea rax, [rip + arg_no_pager]
    mov [rsp + 24], rax
    mov qword ptr [rsp + 32], 0
    mov rdi, rsp
    lea rsi, [rip + scratch_io]
    mov edx, 32768
    mov ecx, 10000
    call exec_capture
    test rax, rax
    jns .Lal_ok
    xor eax, eax
.Lal_ok:
    mov rdi, r12
    mov rdx, rax
    call wrap_cmd_json
    add rsp, 48
    pop r12
    ret
api_network:
    push rbx
    push r12
    sub rsp, 48
    mov r12, rdi
    mov rdi, r12
    lea rsi, [rip + .L_nw1]
    call buf_append_cstr
    mov rbx, rax
    lea rax, [rip + bin_ss]
    mov [rsp], rax
    lea rax, [rip + arg_ss_tulnp]
    mov [rsp + 8], rax
    mov qword ptr [rsp + 16], 0
    mov rdi, rsp
    lea rsi, [rip + scratch_io]
    mov edx, 16384
    mov ecx, 10000
    call exec_capture
    test rax, rax
    jns .Lan_ss_ok
    xor eax, eax
.Lan_ss_ok:
    mov rdi, rbx
    lea rsi, [rip + scratch_io]
    mov rdx, rax
    call buf_append_json_escaped
    mov rdi, rax
    lea rsi, [rip + .L_nw2]
    call buf_append_cstr
    mov rbx, rax
    lea rax, [rip + bin_ufw]
    mov [rsp], rax
    lea rax, [rip + arg_status]
    mov [rsp + 8], rax
    lea rax, [rip + arg_numbered]
    mov [rsp + 16], rax
    mov qword ptr [rsp + 24], 0
    mov rdi, rsp
    lea rsi, [rip + scratch_io]
    mov edx, 16384
    mov ecx, 10000
    call exec_capture
    test rax, rax
    jns .Lan_ufw_ok
    xor eax, eax
.Lan_ufw_ok:
    mov rdi, rbx
    lea rsi, [rip + scratch_io]
    mov rdx, rax
    call buf_append_json_escaped
    mov rdi, rax
    lea rsi, [rip + .L_out2]
    call buf_append_cstr
    sub rax, r12
    add rsp, 48
    pop r12
    pop rbx
    ret
.section .rodata
.L_nw1: .asciz "{\"sockets\":\""
.L_nw2: .asciz "\",\"ufw\":\""
.section .text
api_ufw_action:
    mov rdi, rdi
    lea rsi, [rip + .L_err_json]
    call buf_append_cstr
    ret
api_fs_list:
    push rbx
    push r12
    push r13
    push r14
    sub rsp, 4128
    mov r12, rdi
    test rsi, rsi
    jz .Lfl_default
    mov rdi, rsi
    lea rsi, [rip + .L_key_path]
    lea rdx, [rip + scratch_path]
    call json_get_string
    cmp rax, 1
    jl .Lfl_default
    cmp byte ptr [rip + scratch_path], '/'
    jne .Lfl_default
    lea r8, [rip + scratch_path]
    jmp .Lfl_open
.Lfl_default:
    lea r8, [rip + path_root]
.Lfl_open:
    push r8
    mov rdi, r12
    lea rsi, [rip + .L_fs1]
    call buf_append_cstr
    mov r13, rax
    pop rsi
    mov eax, SYS_OPENAT
    mov edi, AT_FDCWD
    mov edx, O_RDONLY | O_DIRECTORY
    xor r10d, r10d
    syscall
    test rax, rax
    js .Lfl_done
    mov r14d, eax
    xor ebx, ebx
.Lfl_loop:
    mov eax, SYS_GETDENTS64
    mov edi, r14d
    mov rsi, rsp
    mov edx, 4096
    syscall
    test rax, rax
    jle .Lfl_close
    xor ecx, ecx
.Lfl_ent:
    cmp rcx, rax
    jae .Lfl_loop
    movzx edx, word ptr [rsp + rcx + 16]
    cmp ebx, 128
    jae .Lfl_close
    push rax
    push rcx
    push rdx
    test ebx, ebx
    jz .Lfl_nc
    mov byte ptr [r13], ','
    inc r13
.Lfl_nc:
    mov byte ptr [r13], '"'
    inc r13
    mov rax, [rsp + 8]
    lea rsi, [rsp + rax + 19 + 24]
    mov rdi, rsi
    call str_len
    mov rdx, rax
    mov rdi, r13
    mov rax, [rsp + 8]
    lea rsi, [rsp + rax + 19 + 24]
    call buf_append_json_escaped
    mov r13, rax
    mov byte ptr [r13], '"'
    inc r13
    inc ebx
    pop rdx
    pop rcx
    pop rax
    add rcx, rdx
    jmp .Lfl_ent
.Lfl_close:
    mov eax, SYS_CLOSE
    mov edi, r14d
    syscall
.Lfl_done:
    mov rdi, r13
    lea rsi, [rip + .L_arr_end]
    call buf_append_cstr
    sub rax, r12
    add rsp, 4128
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
.section .rodata
.L_fs1: .asciz "{\"entries\":["
.section .text
api_fs_read:
    push r12
    mov r12, rdi
    mov rdi, rsi
    lea rsi, [rip + .L_key_path]
    lea rdx, [rip + scratch_path]
    call json_get_string
    test rax, rax
    jle .Lfr_bad
    lea rdi, [rip + scratch_path]
    lea rsi, [rip + scratch_io]
    mov edx, 32768
    call read_file_to_buf
    test rax, rax
    js .Lfr_bad
    mov rdi, r12
    mov rdx, rax
    call wrap_cmd_json
    pop r12
    ret
.Lfr_bad:
    mov rdi, r12
    lea rsi, [rip + .L_err_json]
    call buf_append_cstr
    sub rax, r12
    pop r12
    ret
api_fs_write:
    push rbx
    push r12
    push r13
    mov r12, rdi
    mov r13, rsi
    mov rdi, r13
    lea rsi, [rip + .L_key_path]
    lea rdx, [rip + scratch_path]
    call json_get_string
    cmp rax, 2
    jl .Lfw_bad
    cmp byte ptr [rip + scratch_path], '/'
    jne .Lfw_bad
    mov rdi, r13
    lea rsi, [rip + .L_key_content]
    lea rdx, [rip + scratch_io]
    call json_get_string
    test rax, rax
    js .Lfw_bad
    mov rbx, rax
    lea rdi, [rip + scratch_cmd]
    lea rsi, [rip + scratch_path]
    call buf_append_cstr
    mov rdi, rax
    lea rsi, [rip + .L_tmp_sfx]
    call buf_append_cstr
    mov byte ptr [rax], 0
    mov eax, SYS_OPENAT
    mov edi, AT_FDCWD
    lea rsi, [rip + scratch_cmd]
    mov edx, O_WRONLY | O_CREAT | O_TRUNC
    mov r10d, 0644
    syscall
    test rax, rax
    js .Lfw_bad
    mov r13d, eax
    mov eax, SYS_WRITE
    mov edi, r13d
    lea rsi, [rip + scratch_io]
    mov rdx, rbx
    syscall
    mov rbx, rax
    mov eax, SYS_CLOSE
    mov edi, r13d
    syscall
    test rbx, rbx
    js .Lfw_bad
    mov eax, SYS_RENAME
    lea rdi, [rip + scratch_cmd]
    lea rsi, [rip + scratch_path]
    syscall
    test rax, rax
    js .Lfw_bad
    mov rdi, r12
    lea rsi, [rip + .L_ok_json]
    call buf_append_cstr
    sub rax, r12
    pop r13
    pop r12
    pop rbx
    ret
.Lfw_bad:
    mov rdi, r12
    lea rsi, [rip + .L_err_json]
    call buf_append_cstr
    sub rax, r12
    pop r13
    pop r12
    pop rbx
    ret
.section .rodata
.L_tmp_sfx: .asciz ".ngdtin.tmp"
.section .text
api_exec:
    push r12
    sub rsp, 48
    mov r12, rdi
    mov rdi, rsi
    lea rsi, [rip + .L_key_cmd]
    lea rdx, [rip + scratch_cmd]
    call json_get_string
    test rax, rax
    jle .Lae_bad
    lea rax, [rip + bin_sh]
    mov [rsp], rax
    lea rax, [rip + arg_sh_c]
    mov [rsp + 8], rax
    lea rax, [rip + scratch_cmd]
    mov [rsp + 16], rax
    mov qword ptr [rsp + 24], 0
    mov rdi, rsp
    lea rsi, [rip + scratch_io]
    mov edx, 32768
    mov ecx, 15000
    call exec_capture
    test rax, rax
    jns .Lae_ok
    xor eax, eax
.Lae_ok:
    mov rdi, r12
    mov rdx, rax
    call wrap_cmd_json
    add rsp, 48
    pop r12
    ret
.Lae_bad:
    mov rdi, r12
    lea rsi, [rip + .L_err_json]
    call buf_append_cstr
    sub rax, r12
    add rsp, 48
    pop r12
    ret
