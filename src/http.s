.intel_syntax noprefix
.include "syscalls.inc"
.section .rodata
hdr_200_json:
    .ascii "HTTP/1.1 200 OK\r\nContent-Type: application/json; charset=utf-8\r\n"
.equ hdr_200_json_len, . - hdr_200_json
hdr_200_html:
    .ascii "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\n"
.equ hdr_200_html_len, . - hdr_200_html
hdr_400_json:
    .ascii "HTTP/1.1 400 Bad Request\r\nContent-Type: application/json; charset=utf-8\r\n"
.equ hdr_400_json_len, . - hdr_400_json
hdr_401_json:
    .ascii "HTTP/1.1 401 Unauthorized\r\nContent-Type: application/json; charset=utf-8\r\n"
.equ hdr_401_json_len, . - hdr_401_json
hdr_403_json:
    .ascii "HTTP/1.1 403 Forbidden\r\nContent-Type: application/json; charset=utf-8\r\n"
.equ hdr_403_json_len, . - hdr_403_json
hdr_404_json:
    .ascii "HTTP/1.1 404 Not Found\r\nContent-Type: application/json; charset=utf-8\r\n"
.equ hdr_404_json_len, . - hdr_404_json
hdr_429_json:
    .ascii "HTTP/1.1 429 Too Many Requests\r\nContent-Type: application/json; charset=utf-8\r\n"
.equ hdr_429_json_len, . - hdr_429_json
hdr_common:
    .ascii "Connection: close\r\nX-Content-Type-Options: nosniff\r\nX-Frame-Options: DENY\r\nCache-Control: no-store\r\nContent-Length: "
.equ hdr_common_len, . - hdr_common
hdr_set_cookie_prefix:
    .ascii "Set-Cookie: ngdtin_sid="
.equ hdr_set_cookie_prefix_len, . - hdr_set_cookie_prefix
hdr_set_cookie_suffix:
    .ascii "; Path=/; HttpOnly; SameSite=Strict\r\n"
.equ hdr_set_cookie_suffix_len, . - hdr_set_cookie_suffix
hdr_clear_cookie:
    .ascii "Set-Cookie: ngdtin_sid=deleted; Path=/; Max-Age=0; HttpOnly; SameSite=Strict\r\n"
.equ hdr_clear_cookie_len, . - hdr_clear_cookie
hdr_crlf2:
    .ascii "\r\n\r\n"
.equ hdr_crlf2_len, . - hdr_crlf2
hex_uc:
    .ascii "0123456789ABCDEF"
.section .text
.global str_len
.global str_eq
.global str_starts_with
.global buf_append_bytes
.global buf_append_cstr
.global buf_append_u64
.global buf_append_i64
.global buf_append_json_escaped
.global http_parse_request
.global http_parse_content_length
.global http_send_response
.global json_get_string
str_len:
    xor eax, eax
.Lsl_loop:
    cmp byte ptr [rdi + rax], 0
    je .Lsl_done
    inc rax
    jmp .Lsl_loop
.Lsl_done:
    ret
str_eq:
    xor ecx, ecx
.Lseq_loop:
    mov al, [rdi + rcx]
    cmp al, [rsi + rcx]
    jne .Lseq_no
    test al, al
    jz .Lseq_yes
    inc rcx
    jmp .Lseq_loop
.Lseq_yes:
    mov eax, 1
    ret
.Lseq_no:
    xor eax, eax
    ret
str_starts_with:
    xor ecx, ecx
.Lssw_loop:
    mov al, [rsi + rcx]
    test al, al
    jz .Lssw_yes
    cmp al, [rdi + rcx]
    jne .Lssw_no
    inc rcx
    jmp .Lssw_loop
.Lssw_yes:
    mov eax, 1
    ret
.Lssw_no:
    xor eax, eax
    ret
buf_append_bytes:
    mov rcx, rdx
    rep movsb
    mov rax, rdi
    ret
buf_append_cstr:
    push rdi
    mov rdi, rsi
    call str_len
    pop rdi
    mov rcx, rax
    rep movsb
    mov rax, rdi
    ret
buf_append_u64:
    sub rsp, 32
    mov rax, rsi
    lea r8, [rsp + 31]
    mov byte ptr [r8], 0
    mov ecx, 10
    test rax, rax
    jnz .Lu64_div
    dec r8
    mov byte ptr [r8], '0'
    jmp .Lu64_copy
.Lu64_div:
    xor edx, edx
    div rcx
    add dl, '0'
    dec r8
    mov [r8], dl
    test rax, rax
    jnz .Lu64_div
.Lu64_copy:
    lea rsi, [rsp + 31]
    sub rsi, r8
    mov rcx, rsi
    mov rsi, r8
    rep movsb
    mov rax, rdi
    add rsp, 32
    ret
buf_append_i64:
    test rsi, rsi
    jns buf_append_u64
    mov byte ptr [rdi], '-'
    inc rdi
    neg rsi
    jmp buf_append_u64
buf_append_json_escaped:
    push rbx
    lea r8, [rip + hex_uc]
.Ljse_loop:
    test rdx, rdx
    jz .Ljse_done
    movzx eax, byte ptr [rsi]
    inc rsi
    dec rdx
    cmp al, '"'
    je .Ljse_quote
    cmp al, '\\'
    je .Ljse_bslash
    cmp al, 10
    je .Ljse_lf
    cmp al, 13
    je .Ljse_cr
    cmp al, 9
    je .Ljse_tab
    cmp al, 32
    jb .Ljse_ctrl
    mov [rdi], al
    inc rdi
    jmp .Ljse_loop
.Ljse_quote:
    mov word ptr [rdi], 0x225C
    add rdi, 2
    jmp .Ljse_loop
.Ljse_bslash:
    mov word ptr [rdi], 0x5C5C
    add rdi, 2
    jmp .Ljse_loop
.Ljse_lf:
    mov word ptr [rdi], 0x6E5C
    add rdi, 2
    jmp .Ljse_loop
.Ljse_cr:
    mov word ptr [rdi], 0x725C
    add rdi, 2
    jmp .Ljse_loop
.Ljse_tab:
    mov word ptr [rdi], 0x745C
    add rdi, 2
    jmp .Ljse_loop
.Ljse_ctrl:
    mov dword ptr [rdi], 0x3030755C
    mov ecx, eax
    shr ecx, 4
    and eax, 0x0F
    mov bl, [r8 + rcx]
    mov [rdi + 4], bl
    mov bl, [r8 + rax]
    mov [rdi + 5], bl
    add rdi, 6
    jmp .Ljse_loop
.Ljse_done:
    mov rax, rdi
    pop rbx
    ret
find_sub_ci:
    push rbx
    mov r8, rdi
    add r8, rsi
.Lfsci_outer:
    cmp rdi, r8
    jae .Lfsci_no
    xor rcx, rcx
.Lfsci_inner:
    mov al, [rdx + rcx]
    test al, al
    jz .Lfsci_yes
    lea r9, [rdi + rcx]
    cmp r9, r8
    jae .Lfsci_no
    mov bl, [r9]
    cmp bl, 'A'
    jb .Lfsci_cmp
    cmp bl, 'Z'
    ja .Lfsci_cmp
    add bl, 32
.Lfsci_cmp:
    cmp bl, al
    jne .Lfsci_next
    inc rcx
    jmp .Lfsci_inner
.Lfsci_yes:
    mov rax, rdi
    pop rbx
    ret
.Lfsci_next:
    inc rdi
    jmp .Lfsci_outer
.Lfsci_no:
    xor eax, eax
    pop rbx
    ret
.section .rodata
str_cookie_hdr:
    .asciz "cookie:"
str_sid_eq:
    .asciz "ngdtin_sid="
str_csrf_hdr:
    .asciz "x-csrf-token:"
str_cl_hdr:
    .asciz "content-length:"
.section .text
http_parse_content_length:
    lea rdx, [rip + str_cl_hdr]
    call find_sub_ci
    test rax, rax
    jz .Lhcl_zero
    add rax, 15
.Lhcl_sp:
    cmp byte ptr [rax], ' '
    jne .Lhcl_num
    inc rax
    jmp .Lhcl_sp
.Lhcl_num:
    xor ecx, ecx
.Lhcl_loop:
    movzx edx, byte ptr [rax]
    sub edx, '0'
    cmp edx, 9
    ja .Lhcl_done
    imul rcx, rcx, 10
    add rcx, rdx
    inc rax
    jmp .Lhcl_loop
.Lhcl_done:
    mov rax, rcx
    ret
.Lhcl_zero:
    xor eax, eax
    ret
http_parse_request:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12, rdi
    mov r13, rsi
    mov r14, rdx
    mov rdi, r14
    xor eax, eax
    mov ecx, 16
    rep stosq
    cmp r13, 14
    jb .Lhp_bad
    mov dword ptr [r14], 0
    cmp dword ptr [r12], 0x20544547
    je .Lhp_get
    cmp dword ptr [r12], 0x54534F50
    jne .Lhp_bad
    cmp byte ptr [r12 + 4], ' '
    jne .Lhp_bad
    mov dword ptr [r14], 2
    lea rbx, [r12 + 5]
    jmp .Lhp_path
.Lhp_get:
    mov dword ptr [r14], 1
    lea rbx, [r12 + 4]
.Lhp_path:
    mov [r14 + 8], rbx
    xor ecx, ecx
.Lhp_path_scan:
    mov al, [rbx + rcx]
    cmp al, ' '
    je .Lhp_path_end
    cmp al, '?'
    je .Lhp_query
    cmp al, 13
    je .Lhp_bad
    cmp al, 0
    je .Lhp_bad
    inc rcx
    cmp rcx, 512
    jb .Lhp_path_scan
    jmp .Lhp_bad
.Lhp_query:
    mov byte ptr [rbx + rcx], 0
    lea r8, [rbx + rcx + 1]
    mov [r14 + 16], r8
.Lhp_q_scan:
    mov al, [r8]
    cmp al, ' '
    je .Lhp_q_end
    cmp al, 13
    je .Lhp_bad
    cmp al, 0
    je .Lhp_bad
    inc r8
    jmp .Lhp_q_scan
.Lhp_q_end:
    mov byte ptr [r8], 0
    jmp .Lhp_find_body
.Lhp_path_end:
    mov byte ptr [rbx + rcx], 0
.Lhp_find_body:
    mov rdi, r12
    mov rcx, r13
    sub rcx, 3
    jbe .Lhp_bad
    xor r8d, r8d
.Lhp_crlf_loop:
    cmp dword ptr [rdi + r8], 0x0A0D0A0D
    je .Lhp_hdr_end
    inc r8
    cmp r8, rcx
    jb .Lhp_crlf_loop
    jmp .Lhp_bad
.Lhp_hdr_end:
    lea rax, [rdi + r8 + 4]
    mov [r14 + 40], rax
    mov r9, r13
    sub r9, r8
    sub r9, 4
    mov [r14 + 48], r9
    mov r15, r8
    mov rdi, r12
    mov rsi, r15
    lea rdx, [rip + str_cookie_hdr]
    call find_sub_ci
    test rax, rax
    jz .Lhp_chk_csrf
    mov rdi, rax
    mov rsi, r12
    add rsi, r15
    sub rsi, rdi
    lea rdx, [rip + str_sid_eq]
    call find_sub_ci
    test rax, rax
    jz .Lhp_chk_csrf
    add rax, 11
    mov [r14 + 24], rax
.Lhp_chk_csrf:
    mov rdi, r12
    mov rsi, r15
    lea rdx, [rip + str_csrf_hdr]
    call find_sub_ci
    test rax, rax
    jz .Lhp_ok
    add rax, 13
.Lhp_skip_sp:
    cmp byte ptr [rax], ' '
    jne .Lhp_csrf_set
    inc rax
    jmp .Lhp_skip_sp
.Lhp_csrf_set:
    mov [r14 + 32], rax
.Lhp_ok:
    mov eax, 1
    jmp .Lhp_done
.Lhp_bad:
    xor eax, eax
.Lhp_done:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
json_get_string:
    push rbx
    push r12
    push r13
    mov r12, rdi
    mov r13, rsi
    mov rbx, rdx
    xor ecx, ecx
.Ljgs_scan:
    cmp byte ptr [r12], 0
    je .Ljgs_no
    mov rdi, r12
    mov rsi, r13
    call str_starts_with
    test eax, eax
    jnz .Ljgs_found_key
    inc r12
    jmp .Ljgs_scan
.Ljgs_found_key:
    mov rdi, r13
    call str_len
    add r12, rax
.Ljgs_find_val:
    mov al, [r12]
    test al, al
    jz .Ljgs_no
    cmp al, '"'
    je .Ljgs_val_start
    inc r12
    jmp .Ljgs_find_val
.Ljgs_val_start:
    inc r12
    xor ecx, ecx
.Ljgs_copy:
    mov al, [r12]
    test al, al
    jz .Ljgs_no
    cmp al, '"'
    je .Ljgs_end
    cmp al, '\\'
    jne .Ljgs_store
    inc r12
    mov al, [r12]
    test al, al
    jz .Ljgs_no
    cmp al, 'n'
    je .Ljgs_esc_n
    cmp al, 'r'
    je .Ljgs_esc_r
    cmp al, 't'
    je .Ljgs_esc_t
    jmp .Ljgs_store
.Ljgs_esc_n:
    mov al, 10
    jmp .Ljgs_store
.Ljgs_esc_r:
    mov al, 13
    jmp .Ljgs_store
.Ljgs_esc_t:
    mov al, 9
.Ljgs_store:
    cmp rcx, 4090
    jae .Ljgs_end
    mov [rbx + rcx], al
    inc rcx
    inc r12
    jmp .Ljgs_copy
.Ljgs_end:
    mov byte ptr [rbx + rcx], 0
    mov rax, rcx
    pop r13
    pop r12
    pop rbx
    ret
.Ljgs_no:
    mov byte ptr [rbx], 0
    mov rax, -1
    pop r13
    pop r12
    pop rbx
    ret
http_send_response:
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 512
    mov r12d, edi
    mov r13, rdx
    mov r14, rcx
    mov r15, r8
    mov rdi, rsp
    cmp esi, 200
    je .Lhs_200
    cmp esi, 201
    je .Lhs_201
    cmp esi, 400
    je .Lhs_400
    cmp esi, 401
    je .Lhs_401
    cmp esi, 403
    je .Lhs_403
    cmp esi, 429
    je .Lhs_429
    lea rsi, [rip + hdr_404_json]
    mov edx, hdr_404_json_len
    jmp .Lhs_copy_status
.Lhs_200:
    lea rsi, [rip + hdr_200_json]
    mov edx, hdr_200_json_len
    jmp .Lhs_copy_status
.Lhs_201:
    lea rsi, [rip + hdr_200_html]
    mov edx, hdr_200_html_len
    jmp .Lhs_copy_status
.Lhs_400:
    lea rsi, [rip + hdr_400_json]
    mov edx, hdr_400_json_len
    jmp .Lhs_copy_status
.Lhs_401:
    lea rsi, [rip + hdr_401_json]
    mov edx, hdr_401_json_len
    jmp .Lhs_copy_status
.Lhs_403:
    lea rsi, [rip + hdr_403_json]
    mov edx, hdr_403_json_len
    jmp .Lhs_copy_status
.Lhs_429:
    lea rsi, [rip + hdr_429_json]
    mov edx, hdr_429_json_len
.Lhs_copy_status:
    call buf_append_bytes
    mov rdi, rax
    test r15, r15
    jz .Lhs_common
    cmp r15, 1
    je .Lhs_clear_ck
    lea rsi, [rip + hdr_set_cookie_prefix]
    mov edx, hdr_set_cookie_prefix_len
    call buf_append_bytes
    mov rdi, rax
    mov rsi, r15
    mov edx, 64
    call buf_append_bytes
    mov rdi, rax
    lea rsi, [rip + hdr_set_cookie_suffix]
    mov edx, hdr_set_cookie_suffix_len
    call buf_append_bytes
    mov rdi, rax
    jmp .Lhs_common
.Lhs_clear_ck:
    lea rsi, [rip + hdr_clear_cookie]
    mov edx, hdr_clear_cookie_len
    call buf_append_bytes
    mov rdi, rax
.Lhs_common:
    lea rsi, [rip + hdr_common]
    mov edx, hdr_common_len
    call buf_append_bytes
    mov rdi, rax
    mov rsi, r14
    call buf_append_u64
    mov rdi, rax
    lea rsi, [rip + hdr_crlf2]
    mov edx, hdr_crlf2_len
    call buf_append_bytes
    mov rbx, rax
    sub rbx, rsp
    mov eax, SYS_WRITE
    mov edi, r12d
    mov rsi, rsp
    mov rdx, rbx
    syscall
    test r14, r14
    jz .Lhs_done
    mov rbx, r13
    mov r15, r14
.Lhs_body_loop:
    mov eax, SYS_WRITE
    mov edi, r12d
    mov rsi, rbx
    mov rdx, r15
    syscall
    test rax, rax
    jle .Lhs_done
    add rbx, rax
    sub r15, rax
    jnz .Lhs_body_loop
.Lhs_done:
    add rsp, 512
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret
