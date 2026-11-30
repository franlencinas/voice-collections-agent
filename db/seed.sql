INSERT INTO debtors (id, full_name, doc_last4, birth_date, phone, opt_out) VALUES
  (1, 'Carlos Mendoza',  '4821', '1988-03-14', '+57 300 111 0001', FALSE), -- deuda chica y reciente
  (2, 'Lucía Fernández', '7305', '1979-11-02', '+57 300 111 0002', FALSE), -- más de 90 días
  (3, 'Jorge Ramírez',   '1190', '1985-07-25', '+57 300 111 0003', TRUE),  -- ya pidió opt-out
  (4, 'Marta Quispe',    '6603', '1972-01-30', '+57 300 111 0004', FALSE), -- deuda alta
  (5, 'Andrés Torres',   '3357', '1993-09-09', '+57 300 111 0005', FALSE); -- prueba wrong_person
SELECT setval('debtors_id_seq', 5);

INSERT INTO debts (debtor_id, product, amount, days_overdue) VALUES
  (1, 'Tarjeta de crédito',   450000, 12),
  (2, 'Crédito de consumo',  3200000, 120),
  (3, 'Tarjeta de crédito',  1100000, 45),
  (4, 'Crédito de libre inversión', 18500000, 60),
  (5, 'Microcrédito',         900000, 25);
