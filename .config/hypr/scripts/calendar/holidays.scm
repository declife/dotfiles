#!/usr/bin/env -S guile --no-auto-compile -s
!#
;;; 日本の祝日 + 中国の祭日（当日のみ）を ICS で出力する
;;; 使い方: guile holidays.scm [年] [-l]
;;;   -l をつけると「日付 名前」のテキスト一覧（rofi などに渡す用）
;;; 対応範囲: 日本の祝日は 2022〜2099 年の現行法、中国は 1901〜2099 年

(use-modules (srfi srfi-1) (ice-9 format))

;;; ---------- 日付計算（1970-01-01 からの通算日数） ----------
(define (days-from-civil y m d)
  (let* ((y   (if (<= m 2) (- y 1) y))
         (era (floor-quotient y 400))
         (yoe (- y (* era 400)))
         (doy (+ (quotient (+ (* 153 (+ m (if (> m 2) -3 9))) 2) 5) (- d 1)))
         (doe (+ (* yoe 365) (quotient yoe 4) (- (quotient yoe 100)) doy)))
    (+ (* era 146097) doe -719468)))

(define (civil-from-days z)
  (let* ((z   (+ z 719468))
         (era (floor-quotient z 146097))
         (doe (- z (* era 146097)))
         (yoe (quotient (- doe (quotient doe 1460) (- (quotient doe 36524))
                           (quotient doe 146096)) 365))
         (doy (- doe (- (+ (* 365 yoe) (quotient yoe 4)) (quotient yoe 100))))
         (mp  (quotient (+ (* 5 doy) 2) 153))
         (d   (+ (- doy (quotient (+ (* 153 mp) 2) 5)) 1))
         (m   (if (< mp 10) (+ mp 3) (- mp 9)))
         (y   (+ yoe (* era 400) (if (<= m 2) 1 0))))
    (list y m d)))

(define (weekday z) (modulo (+ z 4) 7))   ; 0=日曜 … 6=土曜

;;; ---------- 旧暦 → 新暦 ----------
;;; 1900〜2099 年の各年: 下位4ビット = 閏月(0=なし)、
;;; 5ビット目以降 = 各月(閏月も順番に含む)が大の月(30日)なら1
(define lunar-table
  #(#x16d28 #x07520 #x0ea50 #x164a5 #x064b0 #x0a9b0 #x15564 #x056a0 #x0b590 #x17522
    #x07520 #x1b256 #x0b250 #x0a4b0 #x14ab5 #x02ad0 #x056b0 #x0b692 #x0da90 #x1d927
    #x0e920 #x0d250 #x1a4d5 #x0a560 #x02b60 #x15b54 #x06d40 #x0ea90 #x1e922 #x0e920
    #x0d266 #x052b0 #x0a570 #x12b65 #x0b5a0 #x06d40 #x0ec93 #x07490 #x16937 #x0a930
    #x052b0 #x0a5b6 #x0aad0 #x056a0 #x1b554 #x0ba40 #x0b490 #x1a932 #x0a950 #x152d7
    #x05360 #x0aad0 #x15aa5 #x05b20 #x0da50 #x1d4a3 #x0d4a0 #x0a958 #x0a970 #x05560
    #x0ab56 #x0ad50 #x06d20 #x0ea54 #x0ea50 #x064a0 #x0c973 #x0a9b0 #x155a7 #x056a0
    #x0b690 #x17525 #x0b520 #x0b250 #x164b4 #x0a4b0 #x14ab8 #x02ad0 #x056d0 #x0b696
    #x0da90 #x0d920 #x1d254 #x0d250 #x1a4da #x0a560 #x02b60 #x05b56 #x06d50 #x0ea90
    #x1e925 #x0e920 #x0d260 #x0a563 #x0a570 #x14d68 #x035a0 #x06d50 #x16c95 #x07490
    #x06930 #x152b4 #x052b0 #x0a5b0 #x155a2 #x056a0 #x1b557 #x0ba40 #x0b490 #x1a935
    #x0a950 #x052d0 #x0aad4 #x0ab50 #x15aa9 #x05d20 #x0da50 #x1d4a6 #x0d4a0 #x0c950
    #x152e4 #x05560 #x0ab50 #x15b22 #x06d20 #x0ea56 #x07250 #x064b0 #x0c975 #x0cab0
    #x055a0 #x0ad63 #x0b690 #x1752b #x0b520 #x0b250 #x1a4b6 #x0a4b0 #x04ab0 #x055b5
    #x05ad0 #x0b6a0 #x1b522 #x0d920 #x1d257 #x0d250 #x0a550 #x14ad5 #x04b60 #x05b50
    #x0daa3 #x0ec90 #x1e928 #x0e920 #x0d260 #x0a566 #x0a570 #x05560 #x06d54 #x07550
    #x07490 #x0e933 #x06930 #x152b7 #x052b0 #x0a5b0 #x155a5 #x056a0 #x0b650 #x174a4
    #x0b4a0 #x1a958 #x0a950 #x052d0 #x0aad6 #x0ab50 #x05aa0 #x0ba54 #x0da50 #x0d4a0
    #x1c953 #x0c960 #x194e7 #x05560 #x0ab50 #x15b25 #x06d20 #x0ea50 #x0e4a4 #x068b0
    #x0c978 #x04ab0 #x055b0 #x0ad66 #x0b6a0 #x07520 #x17254 #x0b450 #x0a8b0 #x149b2))

(define lunar-epoch (days-from-civil 1900 1 31))  ; 旧暦 1900/1/1

(define (lunar-info y) (vector-ref lunar-table (- y 1900)))
(define (leap-month y) (logand (lunar-info y) #xf))
(define (month-count y) (if (zero? (leap-month y)) 12 13))
(define (month-len y i)  ; i 番目の月(0始まり、閏月込み)の日数
  (if (logbit? (+ 4 i) (lunar-info y)) 30 29))
(define (year-len y)
  (fold + 0 (map (lambda (i) (month-len y i)) (iota (month-count y)))))

(define (lunar->days y m d)
  (let* ((lp  (leap-month y))
         (idx (+ (- m 1) (if (and (> lp 0) (> m lp)) 1 0))))
    (+ lunar-epoch
       (fold + 0 (map year-len (iota (- y 1900) 1900)))
       (fold + 0 (map (lambda (i) (month-len y i)) (iota idx)))
       (- d 1))))

;;; ---------- 新暦 → 旧暦 ----------
;; 通算日数 z → (年 月 日 閏月か)。対応範囲外なら #f
(define (days->lunar z)
  (let loop-year ((y 1900) (off (- z lunar-epoch)))
    (cond ((or (< off 0) (> y 2099)) #f)
          ((>= off (year-len y)) (loop-year (+ y 1) (- off (year-len y))))
          (else
           (let ((lp (leap-month y)))
             (let loop-month ((i 0) (off off))
               (if (>= off (month-len y i))
                   (loop-month (+ i 1) (- off (month-len y i)))
                   ;; i 番目の月 → 月の番号と閏月かどうか
                   (let ((m (if (and (> lp 0) (> i lp)) i (+ i 1)))
                         (leap? (and (> lp 0) (= i lp))))
                     (list y (if leap? lp m) (+ off 1) leap?)))))))))

(define lunar-month-names
  #("正月" "二月" "三月" "四月" "五月" "六月" "七月" "八月" "九月" "十月" "冬月" "腊月"))

(define (lunar-month-name m leap?)
  (string-append (if leap? "闰" "") (vector-ref lunar-month-names (- m 1))))

(define (lunar-day-name d)
  (let ((digits #("" "一" "二" "三" "四" "五" "六" "七" "八" "九" "十")))
    (cond ((= d 10) "初十")
          ((= d 20) "二十")
          ((= d 30) "三十")
          (else (string-append (vector-ref #("初" "十" "廿") (quotient d 10))
                               (vector-ref digits (remainder d 10)))))))

;;; ---------- 中国の祭日 ----------
(define (qingming y)  ; 清明（2001〜2099 年用の簡易式）
  (let ((c (modulo y 100)))
    (days-from-civil y 4 (- (inexact->exact (floor (+ (* c 0.2422) 4.81))) (quotient c 4)))))

(define (china-festivals y)
  (list (cons (days-from-civil y 1 1)  "元旦")
        (cons (lunar->days y 1 1)      "春节")
        (cons (qingming y)             "清明节")
        (cons (days-from-civil y 5 1)  "劳动节")
        (cons (lunar->days y 5 5)      "端午节")
        (cons (lunar->days y 8 15)     "中秋节")
        (cons (days-from-civil y 10 1) "国庆节")
        ;; 法定休日ではない伝統の祭日も入れたい場合はコメントを外す
        ;; (cons (lunar->days y 1 15)  "元宵节")
        ;; (cons (lunar->days y 7 7)   "七夕")
        ;; (cons (lunar->days y 9 9)   "重阳节")
        ))

;;; ---------- 日本の祝日 ----------
(define (nth-monday y m n)
  (let ((first (days-from-civil y m 1)))
    (+ first (modulo (- 1 (weekday first)) 7) (* 7 (- n 1)))))

(define (equinox y base)  ; 春分(20.8431)・秋分(23.2488)、1980〜2099 年用
  (let ((k (- y 1980)))
    (inexact->exact (floor (- (+ base (* 0.242194 k)) (quotient k 4))))))

(define (japan-holidays y)
  (let* ((d (lambda (m dd) (days-from-civil y m dd)))
         (base
          (list (cons (d 1 1)                  "元日")
                (cons (nth-monday y 1 2)       "成人の日")
                (cons (d 2 11)                 "建国記念の日")
                (cons (d 2 23)                 "天皇誕生日")
                (cons (d 3 (equinox y 20.8431)) "春分の日")
                (cons (d 4 29)                 "昭和の日")
                (cons (d 5 3)                  "憲法記念日")
                (cons (d 5 4)                  "みどりの日")
                (cons (d 5 5)                  "こどもの日")
                (cons (nth-monday y 7 3)       "海の日")
                (cons (d 8 11)                 "山の日")
                (cons (nth-monday y 9 3)       "敬老の日")
                (cons (d 9 (equinox y 23.2488)) "秋分の日")
                (cons (nth-monday y 10 2)      "スポーツの日")
                (cons (d 11 3)                 "文化の日")
                (cons (d 11 23)                "勤労感謝の日")))
         (holiday? (lambda (z lst) (assv z lst)))
         ;; 国民の休日: 祝日にはさまれた平日
         (sandwiched
          (filter-map (lambda (h)
                        (let ((z (+ (car h) 1)))
                          (and (not (holiday? z base))
                               (holiday? (+ z 1) base)
                               (cons z "国民の休日"))))
                      base))
         (all (append base sandwiched))
         ;; 振替休日: 日曜の祝日のあと、最初の祝日でない日
         (substitutes
          (filter-map (lambda (h)
                        (and (= (weekday (car h)) 0)
                             (let loop ((z (+ (car h) 1)))
                               (if (holiday? z all) (loop (+ z 1))
                                   (cons z "振替休日")))))
                      all)))
    (append all substitutes)))

;;; ---------- 出力 ----------
(define (fmt-date z sep)
  (apply format #f (string-append "~4,'0d" sep "~2,'0d" sep "~2,'0d")
         (civil-from-days z)))

(define (main args)
  (let* ((list-mode (member "-l" args))
         (nums (filter-map string->number args))
         (y (if (pair? nums) (car nums)
                (+ 1900 (tm:year (localtime (current-time))))))
         (events (sort (append
                        (map (lambda (h) (cons (car h) (string-append "🇯🇵 " (cdr h))))
                             (japan-holidays y))
                        (map (lambda (h) (cons (car h) (string-append "🇨🇳 " (cdr h))))
                             (china-festivals y)))
                       (lambda (a b) (< (car a) (car b))))))
    (if list-mode
        (for-each (lambda (e) (format #t "~a ~a~%" (fmt-date (car e) "-") (cdr e)))
                  events)
        (begin
          (display "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//jp-cn-holidays//EN\r\n")
          (for-each
           (lambda (e i)
             (format #t "BEGIN:VEVENT\r\nUID:~a-~a@jp-cn\r\nDTSTAMP:~aT000000Z\r\n"
                     (fmt-date (car e) "") i (fmt-date (car e) ""))
             (format #t "DTSTART;VALUE=DATE:~a\r\nDTEND;VALUE=DATE:~a\r\n"
                     (fmt-date (car e) "") (fmt-date (+ (car e) 1) ""))
             (format #t "SUMMARY:~a\r\nEND:VEVENT\r\n" (cdr e)))
           events (iota (length events)))
          (display "END:VCALENDAR\r\n")))))

;; 直接実行されたときだけ main を動かす（rofi-cal.scm から load されたときは動かさない）
(when (string=? (basename (car (command-line))) "holidays.scm")
  (main (cdr (command-line))))
