.model small
.stack 100h

.data

; ================= HEADER =================
header db 13,10,'======================================',13,10
       db '    SMART CURRENCY EXCHANGE SYSTEM     ',13,10
       db '======================================',13,10,'$'

; ================= MENU =================
menu db 13,10,'--------------------------------------',13,10
     db '               CURRENCY MENU          ',13,10
     db '--------------------------------------',13,10
     db '  1. USD  (US Dollar)                  ',13,10
     db '  2. SAR  (Saudi Riyal)                ',13,10
     db '  3. AED  (UAE Dirham)                 ',13,10
     db '  4. EUR  (Euro)                       ',13,10
     db '  5. GBP  (British Pound)            ',13,10
     db '--------------------------------------',13,10
     db '  6. EXIT                             ',13,10
     db '--------------------------------------',13,10
     db 'Enter Choice: $'

; ================= BUY/SELL =================
bs db 13,10,' 1. BUY (PKR->Foreign)',13,10
   db ' 2. SELL (Foreign->PKR)',13,10
   db 'Choice: $'

; ================= MESSAGES =================
amtmsg db 13,10,'Enter Amount: $'
invMsg db 13,10,'[!] Invalid Choice!$'
invAmt db 13,10,'[!] Digits Only!$'
overflowMsg db 13,10,'[!] Amount/Result Too Large! Max 4294967295$'
newline db 13,10,'$'

; ================= PROMPT =================
msgAnother db 13,10,'Do you want another transaction? (Yes/No): $'
invYN      db 13,10,'[!] Please enter Yes or No!$'

; ================= RECEIPT STRINGS =================
recTop  db 13,10,'=========== RECEIPT ============',13,10,'$'
recBot  db 13,10,'================================',13,10,'$'
lCurr   db 13,10,'Currency : $'
lMode   db 13,10,'Mode     : $'
lAmt    db 13,10,'Amount   : $'
lRate   db 13,10,'Rate     : $'
lTotal  db 13,10,'Result   : $'

; Currency Name Strings for Receipt
sUSD    db 'USD (US Dollar)$'
sSAR    db 'SAR (Saudi Riyal)$'
sAED    db 'AED (UAE Dirham)$'
sEUR    db 'EUR (Euro)$'
sGBP    db 'GBP (British Pound)$'

sBuy    db 'BUY (PKR -> Foreign)$'
sSell   db 'SELL (Foreign -> PKR)$'

; ================= CURRENCY RATES =================
usdRate dw 280
sarRate dw 75
aedRate dw 77
eurRate dw 315
gbpRate dw 370

; ================= VARIABLES =================
choice  db ?
mode    db ?
amount  dd ?    
rate    dw ?    
res     dd ?    
rem     dw ?    
ynInput db ?

temp_hi dw ?
temp_lo dw ?

.code

; ================= PRINT NUMBER (Pure 16-bit Loop) =================
printNum proc
    push ax
    push bx
    push cx
    push dx

    mov temp_lo, ax
    mov temp_hi, dx
    xor cx, cx          

pn_loop:
    ; 32-bit division by 10 using 16-bit registers
    mov ax, temp_hi
    xor dx, dx
    mov bx, 10
    div bx              
    mov temp_hi, ax     ; High word quotient
    
    mov ax, temp_lo
    div bx              ; DX smooth remainder transfer
    mov temp_lo, ax     ; Low word quotient
    
    push dx             ; Save exact remainder digit
    inc cx
    
    cmp temp_hi, 0
    jne pn_loop
    cmp temp_lo, 0
    jne pn_loop

pn_pop:
    pop dx
    add dl, 48          
    mov ah, 02h
    int 21h
    loop pn_pop

    pop dx
    pop cx
    pop bx
    pop ax
    ret
printNum endp

; ================= GET AMOUNT (32-bit Safe Input) =================
getAmount proc
    push ax
    push bx
    push cx
    push dx

ga_start:                
    lea  dx, amtmsg
    mov  ah, 09h
    int  21h

    mov  word ptr [amount], 0
    mov  word ptr [amount+2], 0

ga_read:                 
    mov  ah, 01h
    int  21h

    cmp  al, 13          ; Enter Key
    je   ga_done

    cmp  al, '0'
    jb   ga_invalid
    cmp  al, '9'
    ja   ga_invalid

    sub  al, 48
    xor  cx, cx
    mov  cl, al          

    ; amount = amount * 10
    mov  ax, word ptr [amount]
    mov  bx, 10
    mul  bx              
    mov  temp_lo, ax
    mov  temp_hi, dx
    
    mov  ax, word ptr [amount+2]
    mul  bx              
    
    cmp  dx, 0
    jne  ga_overflow    
    
    add  ax, temp_hi
    jc   ga_overflow     
    mov  temp_hi, ax
    
    ; Add current digit
    mov  ax, temp_lo
    add  ax, cx
    mov  dx, temp_hi
    adc  dx, 0           
    jc   ga_overflow
    
    mov  word ptr [amount], ax
    mov  word ptr [amount+2], dx
    jmp  ga_read

ga_invalid:
    lea  dx, invAmt
    mov  ah, 09h
    int  21h
    lea  dx, newline
    mov  ah, 09h
    int  21h
    jmp  ga_start

ga_overflow:
    lea  dx, overflowMsg
    mov  ah, 09h
    int  21h
    lea  dx, newline
    mov  ah, 09h
    int  21h
    jmp  ga_start

ga_done:
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret
getAmount endp

; ================= GET BUY/SELL =================
getBuySell proc
    push ax
    push dx              

gbs_again:
    lea  dx, bs
    mov  ah, 09h
    int  21h

    mov  ah, 01h
    int  21h
    sub  al, 48

    cmp  al, 1
    je   gbs_ok
    cmp  al, 2
    je   gbs_ok

    lea  dx, invMsg
    mov  ah, 09h
    int  21h
    jmp  gbs_again

gbs_ok:
    mov  mode, al
    pop  dx              
    pop  ax
    ret
getBuySell endp

; ================= CALCULATION =================
calc proc
    push ax
    push bx
    push cx
    push dx              

    cmp  mode, 1
    je   calc_buy

calc_sell:
    ; SELL: PKR = Foreign * Rate 
    mov  ax, word ptr [amount]
    mul  rate            
    mov  word ptr [res], ax
    mov  cx, dx          
    
    mov  ax, word ptr [amount+2]
    mul  rate            
    add  ax, cx
    jc   calc_overflow   
    cmp  dx, 0
    jne  calc_overflow   
    
    mov  word ptr [res+2], ax
    jmp  calc_done

calc_buy:
    ; BUY: Foreign = PKR / Rate
    mov  bx, rate
    
    ; Step 1: High Word Division
    mov  ax, word ptr [amount+2]
    xor  dx, dx
    div  bx
    mov  word ptr [res+2], ax   
    
    ; Step 2: Low Word Division
    mov  ax, word ptr [amount]
    div  bx
    mov  word ptr [res], ax     
    mov  rem, dx                
    jmp  calc_done

calc_overflow:
    lea  dx, overflowMsg
    mov  ah, 09h
    int  21h
    mov  word ptr [res], 0
    mov  word ptr [res+2], 0

calc_done:
    pop  dx              
    pop  cx
    pop  bx
    pop  ax
    ret
calc endp

; ================= PRINT RECEIPT =================
printReceipt proc
    push ax              
    push dx

    lea  dx, recTop
    mov  ah, 09h
    int  21h

    ; 1. Currency Display
    lea  dx, lCurr
    mov  ah, 09h
    int  21h
    
    cmp  choice, 1
    je   p_usd
    cmp  choice, 2
    je   p_sar
    cmp  choice, 3
    je   p_aed
    cmp  choice, 4
    je   p_eur
    cmp  choice, 5
    je   p_gbp

p_usd: 
    lea dx, sUSD 
    jmp p_mode_disp
p_sar: 
    lea dx, sSAR 
    jmp p_mode_disp
p_aed: 
    lea dx, sAED 
    jmp p_mode_disp
p_eur: 
    lea dx, sEUR 
    jmp p_mode_disp
p_gbp: 
    lea dx, sGBP

p_mode_disp:
    mov  ah, 09h
    int  21h

    ; 2. Mode Display
    lea  dx, lMode
    mov  ah, 09h
    int  21h
    cmp  mode, 1
    je   p_buy_str
    lea  dx, sSell
    jmp  p_mode_out
p_buy_str:
    lea  dx, sBuy
p_mode_out:
    mov  ah, 09h
    int  21h

    ; 3. Amount Display
    lea  dx, lAmt
    mov  ah, 09h
    int  21h
    mov  ax, word ptr [amount]
    mov  dx, word ptr [amount+2]
    call printNum

    ; 4. Rate Display
    lea  dx, lRate
    mov  ah, 09h
    int  21h
    mov  ax, rate
    xor  dx, dx
    call printNum

    ; 5. Result Display
    lea  dx, lTotal
    mov  ah, 09h
    int  21h
    mov  ax, word ptr [res]
    mov  dx, word ptr [res+2]
    call printNum

    lea  dx, recBot
    mov  ah, 09h
    int  21h

    pop  dx
    pop  ax
    ret
printReceipt endp

; ================= MAIN =================
main proc
    mov  ax, @data
    mov  ds, ax

    lea  dx, header
    mov  ah, 09h
    int  21h

show_menu:
    lea  dx, menu
    mov  ah, 09h
    int  21h

    mov  ah, 01h
    int  21h
    sub  al, 48
    mov  choice, al

    cmp  al, 1
    je   set_usd
    cmp  al, 2
    je   set_sar
    cmp  al, 3
    je   set_aed
    cmp  al, 4
    je   set_eur
    cmp  al, 5
    je   set_gbp
    cmp  al, 6
    je   prog_exit

    lea  dx, invMsg
    mov  ah, 09h
    int  21h
    jmp  show_menu

set_usd:
    mov ax, usdRate 
    mov rate, ax 
    jmp run_tx
set_sar:
    mov ax, sarRate 
    mov rate, ax 
    jmp run_tx
set_aed:
    mov ax, aedRate 
    mov rate, ax 
    jmp run_tx
set_eur:
    mov ax, eurRate 
    mov rate, ax 
    jmp run_tx
set_gbp:
    mov ax, gbpRate 
    mov rate, ax

run_tx:
    call getBuySell
    call getAmount
    call calc
    call printReceipt
    jmp  ask_another

; ================= ASK ANOTHER (Handles Full Yes/No String Buffer) =================
ask_another:
    lea  dx, msgAnother
    mov  ah, 09h
    int  21h

    mov  ah, 01h
    int  21h
    mov  ynInput, al     

clear_buffer:
    cmp  al, 13          
    je   check_choice    
    mov  ah, 01h         
    int  21h
    jmp  clear_buffer

check_choice:
    cmp  ynInput, 'Y'
    je   go_menu
    cmp  ynInput, 'y'
    je   go_menu
    cmp  ynInput, 'N'
    je   prog_exit
    cmp  ynInput, 'n'
    je   prog_exit

    lea  dx, invYN
    mov  ah, 09h
    int  21h
    lea  dx, newline
    mov  ah, 09h
    int  21h
    jmp  ask_another

go_menu:
    lea  dx, newline
    mov  ah, 09h
    int  21h
    jmp  show_menu

prog_exit:                
    mov  ah, 4ch
    int  21h

main endp
end main