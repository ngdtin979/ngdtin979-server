.intel_syntax noprefix
.include "syscalls.inc"
.section .rodata
base32_alphabet:
    .ascii "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"
hex_digits:
    .ascii "0123456789abcdef"
.section .bss
.align 64
.global secret_region_start
secret_region_start:
.global totp_secret_raw
totp_secret_raw:
    .space 20
.global totp_secret_b32
totp_secret_b32:
    .space 33
.align 8
last_used_totp_step:
    .space 8
global_fail_count:
    .space 4
global_window_start:
    .space 8
global_locked_until:
    .space 8
.align 64
session_table:
    .space 3072
.align 64
rate_table:
    .space 1536
.global active_csrf_ptr
active_csrf_ptr:
    .space 8
.global secret_region_end
secret_region_end:
.section .text
.global hw_fill_random
.global base32_encode_20
.global sha1_compute
.global hmac_sha1_compute
.global totp_compute_step
.global totp_verify_and_lock
.global session_create
.global session_validate
.global session_destroy
.global zero_all_secrets
.global get_unix_time
get_unix_time:
    sub rsp, 16
    mov eax, SYS_CLOCK_GETTIME
    xor edi, edi
    mov rsi, rsp
    syscall
    mov rax, [rsp]
    add rsp, 16
    ret
hw_fill_random:
    push rbx
    push r12
    push r13
    push r14
    mov r12, rdi
    mov r13, rsi
    xor r14d, r14d
    mov eax, 1
    cpuid
    test ecx, 0x40000000
    jz .Lchk_rdseed
    or r14d, 1
.Lchk_rdseed:
    mov eax, 7
    xor ecx, ecx
    cpuid
    test ebx, 0x00040000
    jz .Lrand_loop
    or r14d, 2
.Lrand_loop:
    test r13, r13
    jz .Lrand_done
    test r14d, 2
    jz .Ltry_rdrand_blk
    mov ecx, 16
.Lrdseed_try:
    rdseed rax
    jc .Lgot_qword
    dec ecx
    jnz .Lrdseed_try
.Ltry_rdrand_blk:
    test r14d, 1
    jz .Ltry_getrandom
    mov ecx, 16
.Lrdrand_try:
    rdrand rax
    jc .Lgot_qword
    dec ecx
    jnz .Lrdrand_try
.Ltry_getrandom:
    mov eax, SYS_GETRANDOM
    mov rdi, r12
    mov rsi, r13
    xor edx, edx
    syscall
    test rax, rax
    jle .Lrand_done
    add r12, rax
    sub r13, rax
    jmp .Lrand_loop
.Lgot_qword:
    cmp r13, 8
    jb .Lcopy_tail
    mov [r12], rax
    add r12, 8
    sub r13, 8
    jmp .Lrand_loop
.Lcopy_tail:
    mov [r12], al
    shr rax, 8
    inc r12
    dec r13
    jnz .Lcopy_tail
.Lrand_done:
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
base32_encode_20:
    push rbx
    lea r8, [rip + base32_alphabet]
    xor r9d, r9d
.Lb32_blk:
    cmp r9d, 4
    jae .Lb32_done
    movzx eax, byte ptr [rdi]
    shl rax, 32
    movzx ebx, byte ptr [rdi + 1]
    shl rbx, 24
    or rax, rbx
    movzx ebx, byte ptr [rdi + 2]
    shl rbx, 16
    or rax, rbx
    movzx ebx, byte ptr [rdi + 3]
    shl rbx, 8
    or rax, rbx
    movzx ebx, byte ptr [rdi + 4]
    or rax, rbx
    mov ecx, 35
    xor r10d, r10d
.Lb32_char:
    mov rdx, rax
    shr rdx, cl
    and edx, 31
    mov bl, [r8 + rdx]
    mov [rsi + r10], bl
    sub ecx, 5
    inc r10d
    cmp r10d, 8
    jb .Lb32_char
    add rdi, 5
    add rsi, 8
    inc r9d
    jmp .Lb32_blk
.Lb32_done:
    mov byte ptr [rsi], 0
    pop rbx
    ret
sha1_process_block:
    push rbp
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 320
    xor ecx, ecx
.Lload_w:
    mov eax, [rsi + rcx * 4]
    bswap eax
    mov [rsp + rcx * 4], eax
    inc ecx
    cmp ecx, 16
    jb .Lload_w
.Lexpand_w:
    mov eax, [rsp + rcx * 4 - 12]
    xor eax, [rsp + rcx * 4 - 32]
    xor eax, [rsp + rcx * 4 - 56]
    xor eax, [rsp + rcx * 4 - 64]
    rol eax, 1
    mov [rsp + rcx * 4], eax
    inc ecx
    cmp ecx, 80
    jb .Lexpand_w
    mov r8d, [rdi]
    mov r9d, [rdi + 4]
    mov r10d, [rdi + 8]
    mov r11d, [rdi + 12]
    mov r12d, [rdi + 16]
    xor ecx, ecx
.Lsha1_round:
    cmp ecx, 20
    jb .Lsha1_r0
    cmp ecx, 40
    jb .Lsha1_r1
    cmp ecx, 60
    jb .Lsha1_r2
    mov eax, r9d
    xor eax, r10d
    xor eax, r11d
    mov edx, 0xCA62C1D6
    jmp .Lsha1_step
.Lsha1_r0:
    mov eax, r10d
    xor eax, r11d
    and eax, r9d
    xor eax, r11d
    mov edx, 0x5A827999
    jmp .Lsha1_step
.Lsha1_r1:
    mov eax, r9d
    xor eax, r10d
    xor eax, r11d
    mov edx, 0x6ED9EBA1
    jmp .Lsha1_step
.Lsha1_r2:
    mov eax, r9d
    and eax, r10d
    mov ebx, r9d
    or ebx, r10d
    and ebx, r11d
    or eax, ebx
    mov edx, 0x8F1BBCDC
.Lsha1_step:
    mov ebp, r8d
    rol ebp, 5
    add eax, ebp
    add eax, r12d
    add eax, edx
    add eax, [rsp + rcx * 4]
    mov r12d, r11d
    mov r11d, r10d
    rol r9d, 30
    mov r10d, r9d
    mov r9d, r8d
    mov r8d, eax
    inc ecx
    cmp ecx, 80
    jb .Lsha1_round
    add [rdi], r8d
    add [rdi + 4], r9d
    add [rdi + 8], r10d
    add [rdi + 12], r11d
    add [rdi + 16], r12d
    add rsp, 320
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    pop rbp
    ret
sha1_compute:
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 160
    mov r12, rdi
    mov r13, rsi
    mov r14, rdx
    mov dword ptr [rsp], 0x67452301
    mov dword ptr [rsp + 4], 0xEFCDAB89
    mov dword ptr [rsp + 8], 0x98BADCFE
    mov dword ptr [rsp + 12], 0x10325476
    mov dword ptr [rsp + 16], 0xC3D2E1F0
    mov r15, r13
.Lsha1_full_blk:
    cmp r15, 64
    jb .Lsha1_tail
    mov rdi, rsp
    mov rsi, r12
    call sha1_process_block
    add r12, 64
    sub r15, 64
    jmp .Lsha1_full_blk
.Lsha1_tail:
    lea rdi, [rsp + 32]
    xor eax, eax
    mov ecx, 16
    rep stosq
    lea rdi, [rsp + 32]
    mov rsi, r12
    mov rcx, r15
    rep movsb
    mov byte ptr [rsp + 32 + r15], 0x80
    cmp r15, 56
    jb .Lsha1_len
    mov rdi, rsp
    lea rsi, [rsp + 32]
    call sha1_process_block
    lea rdi, [rsp + 32]
    xor eax, eax
    mov ecx, 16
    rep stosq
.Lsha1_len:
    mov rax, r13
    shl rax, 3
    bswap rax
    mov [rsp + 32 + 56], rax
    mov rdi, rsp
    lea rsi, [rsp + 32]
    call sha1_process_block
    xor ecx, ecx
.Lsha1_out:
    mov eax, [rsp + rcx * 4]
    bswap eax
    mov [r14 + rcx * 4], eax
    inc ecx
    cmp ecx, 5
    jb .Lsha1_out
    add rsp, 160
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
hmac_sha1_compute:
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 384
    mov rbx, rdi
    mov r15, rsi
    mov r12, rdx
    mov r13, rcx
    mov r14, r8
    mov rdi, rsp
    xor eax, eax
    mov ecx, 16
    rep stosq
    cmp r15, 64
    jbe .Lhmac_copy_key
    mov rdi, rbx
    mov rsi, r15
    mov rdx, rsp
    call sha1_compute
    jmp .Lhmac_make_pads
.Lhmac_copy_key:
    mov rdi, rsp
    mov rsi, rbx
    mov rcx, r15
    rep movsb
.Lhmac_make_pads:
    xor ecx, ecx
.Lhmac_xor_loop:
    mov al, [rsp + rcx]
    mov dl, al
    xor al, 0x36
    xor dl, 0x5C
    mov [rsp + 64 + rcx], al
    mov [rsp + 128 + rcx], dl
    inc ecx
    cmp ecx, 64
    jb .Lhmac_xor_loop
    lea rdi, [rsp + 192]
    lea rsi, [rsp + 64]
    mov ecx, 64
    rep movsb
    cmp r13, 64
    jbe .Lhmac_msg_fit
    mov r13, 64
.Lhmac_msg_fit:
    lea rdi, [rsp + 256]
    mov rsi, r12
    mov rcx, r13
    rep movsb
    lea rdi, [rsp + 192]
    lea rsi, [r13 + 64]
    lea rdx, [rsp + 320]
    call sha1_compute
    lea rdi, [rsp + 192]
    lea rsi, [rsp + 128]
    mov ecx, 64
    rep movsb
    lea rdi, [rsp + 256]
    lea rsi, [rsp + 320]
    mov ecx, 20
    rep movsb
    lea rdi, [rsp + 192]
    mov esi, 84
    mov rdx, r14
    call sha1_compute
    add rsp, 384
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
totp_compute_step:
    sub rsp, 40
    bswap rsi
    mov [rsp], rsi
    mov rdx, rsp
    mov rcx, 8
    lea r8, [rsp + 8]
    mov rsi, 20
    call hmac_sha1_compute
    movzx eax, byte ptr [rsp + 27]
    and eax, 0x0F
    mov eax, [rsp + 8 + rax]
    bswap eax
    and eax, 0x7FFFFFFF
    xor edx, edx
    mov ecx, 1000000
    div ecx
    mov eax, edx
    add rsp, 40
    ret
parse_6digits:
    xor eax, eax
    xor ecx, ecx
.Lp6_loop:
    movzx edx, byte ptr [rdi + rcx]
    sub edx, '0'
    cmp edx, 9
    ja .Lp6_bad
    imul eax, eax, 10
    add eax, edx
    inc ecx
    cmp ecx, 6
    jb .Lp6_loop
    ret
.Lp6_bad:
    mov eax, -1
    ret
totp_verify_and_lock:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12, rdi
    mov r13d, esi
    call get_unix_time
    mov r14, rax
    cmp r14, [rip + global_locked_until]
    jb .Lret_locked
    lea r15, [rip + rate_table]
    xor ecx, ecx
    xor rbx, rbx
.Lfind_rate:
    cmp dword ptr [r15], r13d
    je .Lrate_found
    cmp dword ptr [r15], 0
    jne .Lrate_next
    test rbx, rbx
    jnz .Lrate_next
    mov rbx, r15
.Lrate_next:
    add r15, 24
    inc ecx
    cmp ecx, MAX_RATE_ENTRIES
    jb .Lfind_rate
    mov r15, rbx
    test r15, r15
    jnz .Lrate_init
    lea r15, [rip + rate_table]
.Lrate_init:
    mov [r15], r13d
    mov dword ptr [r15 + 4], 0
    mov qword ptr [r15 + 8], 0
    mov [r15 + 16], r14
.Lrate_found:
    cmp r14, [r15 + 8]
    jb .Lret_locked
    mov rdi, r12
    call parse_6digits
    test eax, eax
    js .Lrecord_fail
    mov r12d, eax
    mov rax, r14
    xor edx, edx
    mov ecx, 30
    div rcx
    mov rbx, rax
    dec rbx
    xor r8d, r8d
.Lstep_loop:
    cmp r8d, 3
    jae .Lrecord_fail
    cmp rbx, [rip + last_used_totp_step]
    jbe .Lstep_next
    push r8
    push rbx
    lea rdi, [rip + totp_secret_raw]
    mov rsi, rbx
    call totp_compute_step
    pop rbx
    pop r8
    xor eax, r12d
    jz .Ltotp_ok
.Lstep_next:
    inc rbx
    inc r8d
    jmp .Lstep_loop
.Ltotp_ok:
    mov [rip + last_used_totp_step], rbx
    mov dword ptr [r15 + 4], 0
    mov qword ptr [r15 + 8], 0
    mov dword ptr [rip + global_fail_count], 0
    xor eax, eax
    jmp .Ltotp_ret
.Lrecord_fail:
    mov eax, [r15 + 4]
    inc eax
    mov [r15 + 4], eax
    mov [r15 + 16], r14
    cmp eax, LOCKOUT_FAIL_LIMIT
    jb .Lchk_global
    lea rax, [r14 + LOCKOUT_SEC]
    mov [r15 + 8], rax
    mov dword ptr [r15 + 4], 0
.Lchk_global:
    mov rax, r14
    sub rax, [rip + global_window_start]
    cmp rax, GLOBAL_WINDOW_SEC
    jbe .Linc_global
    mov [rip + global_window_start], r14
    mov dword ptr [rip + global_fail_count], 1
    mov eax, 1
    jmp .Ltotp_ret
.Linc_global:
    inc dword ptr [rip + global_fail_count]
    cmp dword ptr [rip + global_fail_count], GLOBAL_FAIL_LIMIT
    jb .Lret_bad
    lea rax, [r14 + GLOBAL_LOCK_SEC]
    mov [rip + global_locked_until], rax
    mov dword ptr [rip + global_fail_count], 0
.Lret_locked:
    mov eax, 2
    jmp .Ltotp_ret
.Lret_bad:
    mov eax, 1
.Ltotp_ret:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
bytes_to_hex32:
    lea r8, [rip + hex_digits]
    xor ecx, ecx
.Lb2h_loop:
    movzx eax, byte ptr [rdi + rcx]
    mov edx, eax
    shr edx, 4
    and eax, 0x0F
    mov dl, [r8 + rdx]
    mov al, [r8 + rax]
    mov [rsi + rcx * 2], dl
    mov [rsi + rcx * 2 + 1], al
    inc ecx
    cmp ecx, 32
    jb .Lb2h_loop
    mov byte ptr [rsi + 64], 0
    ret
session_create:
    push rbx
    push r12
    push r13
    push r14
    sub rsp, 32
    mov r12d, edi
    mov r13, rsi
    mov r14, rdx
    call get_unix_time
    mov rbx, rax
    lea r8, [rip + session_table]
    xor ecx, ecx
.Lfind_slot:
    cmp byte ptr [r8], 0
    je .Lslot_found
    add r8, 192
    inc ecx
    cmp ecx, MAX_SESSIONS
    jb .Lfind_slot
    lea r8, [rip + session_table]
.Lslot_found:
    push r8
    lea rdi, [rsp + 8]
    mov esi, 32
    call hw_fill_random
    pop r8
    push r8
    lea rdi, [rsp + 8]
    lea rsi, [r8 + 24]
    call bytes_to_hex32
    pop r8
    mov byte ptr [r8], 1
    mov [r8 + 4], r12d
    mov [r8 + 8], rbx
    mov [r8 + 16], rbx
    mov rdi, r13
    lea rsi, [r8 + 24]
    mov ecx, 65
    rep movsb
    push r8
    lea rdi, [rsp + 8]
    mov esi, 32
    call hw_fill_random
    pop r8
    push r8
    lea rdi, [rsp + 8]
    lea rsi, [r8 + 96]
    call bytes_to_hex32
    pop r8
    mov rdi, r14
    lea rsi, [r8 + 96]
    mov ecx, 65
    rep movsb
    add rsp, 32
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
session_validate:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12, rdi
    mov r13d, esi
    mov r15, rdx
    mov ebx, ecx
    mov qword ptr [rip + active_csrf_ptr], 0
    test r12, r12
    jz .Lsv_fail
    call get_unix_time
    mov r14, rax
    lea r8, [rip + session_table]
    xor ecx, ecx
.Lsv_loop:
    cmp byte ptr [r8], 1
    jne .Lsv_next
    cmp [r8 + 4], r13d
    jne .Lsv_next
    xor edx, edx
    xor eax, eax
.Lsv_cmp:
    mov r9b, [r8 + 24 + rdx]
    xor r9b, [r12 + rdx]
    or al, r9b
    inc edx
    cmp edx, 64
    jb .Lsv_cmp
    test al, al
    jnz .Lsv_next
    mov rax, r14
    sub rax, [r8 + 8]
    cmp rax, SESSION_IDLE_SEC
    ja .Lsv_expire
    mov rax, r14
    sub rax, [r8 + 16]
    cmp rax, SESSION_MAX_SEC
    ja .Lsv_expire
    mov [r8 + 8], r14
    lea rax, [r8 + 96]
    mov [rip + active_csrf_ptr], rax
    test ebx, ebx
    jz .Lsv_ok
    test r15, r15
    jz .Lsv_bad_csrf
    xor edx, edx
    xor eax, eax
.Lsv_csrf_cmp:
    mov r9b, [r8 + 96 + rdx]
    xor r9b, [r15 + rdx]
    or al, r9b
    inc edx
    cmp edx, 64
    jb .Lsv_csrf_cmp
    test al, al
    jnz .Lsv_bad_csrf
.Lsv_ok:
    mov eax, 1
    jmp .Lsv_done
.Lsv_bad_csrf:
    mov eax, 2
    jmp .Lsv_done
.Lsv_expire:
    mov byte ptr [r8], 0
    jmp .Lsv_fail
.Lsv_next:
    add r8, 192
    inc ecx
    cmp ecx, MAX_SESSIONS
    jb .Lsv_loop
.Lsv_fail:
    xor eax, eax
.Lsv_done:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
session_destroy:
    test rdi, rdi
    jz .Lsd_done
    lea r8, [rip + session_table]
    xor ecx, ecx
.Lsd_loop:
    cmp byte ptr [r8], 1
    jne .Lsd_next
    xor edx, edx
    xor eax, eax
.Lsd_cmp:
    mov r9b, [r8 + 24 + rdx]
    xor r9b, [rdi + rdx]
    or al, r9b
    inc edx
    cmp edx, 64
    jb .Lsd_cmp
    test al, al
    jnz .Lsd_next
    mov byte ptr [r8], 0
    jmp .Lsd_done
.Lsd_next:
    add r8, 192
    inc ecx
    cmp ecx, MAX_SESSIONS
    jb .Lsd_loop
.Lsd_done:
    ret
zero_all_secrets:
    lea rdi, [rip + secret_region_start]
    lea rcx, [rip + secret_region_end]
    sub rcx, rdi
    xor eax, eax
    rep stosb
    ret
