


SET SERVEROUTPUT ON;

variable b_mes_anno_proceso varchar2(10);

declare

    --tabla cliente
    v_id_cli cliente.id_cli%type;
      -- para el bucle
    v_primer_id cliente.id_cli%type;
    v_ultimo_id cliente.id_cli%type;
    
      -- nombre cliente
    v_nombre cliente.pnombre_cli%type;
    v_ap_paterno cliente.appaterno_cli%type;
    v_ap_materno cliente.apmaterno_cli%type;
    v_seg_nombre cliente.snombre_cli%type;
    
     -- rut
    v_numrut_cli cliente.numrun_cli%type;
     --renta
    v_renta cliente.renta%type;
    
     -- comuna
    v_comuna_cli cliente.id_comuna%type; -- 85=vitacura, 84=la reina, 80=las condes
     --fecha nacimiento
    v_fecha_nac_cli cliente.fecha_nac_cli%type;
     --tipo de cliente
    v_tipo_cli cliente.id_tipo_cli%type; --B=vip, D=Extranjero
    
    -- datos vacios para guardar
    v_edad number;
    v_puntaje number; -- puntaje del cliente
    v_puntaje_por_edad number; -- para la regla c
    v_nombre_completo varchar2(80); --guardar nombre completo en detalle_de_cliente
    
    -- correo
    v_correo_completo varchar2(180); -- guardar correo completo
    v_correo_ap cliente.appaterno_cli%type;
    v_coreo_edad varchar2(3);
    
    --tabla tramo edad
    
    v_id_tramo tramo_edad.sec_tramo_edad%type;
    v_anno_vig tramo_edad.anno_vig%type;
    v_tr_inf tramo_edad.tramo_inf%type;
    v_tr_sup tramo_edad.tramo_sup%type;
    v_porcentaje_tr tramo_edad.porcentaje%type;
    
    v_anno_tr number; -- anio de proceso
    v_mes_proc number; -- mes de proceso
    
    --contador para el id de detalle_de_cliente
    v_contador_id number := 0;
    v_contador_clientes number := 0;
    

begin
    execute IMMEDIATE 'truncate table detalle_de_clientes'; --borrar datos de la tabla
    
    --preguntar mes y anio para tener periodo
    :b_mes_anno_proceso := '&mes_y_anno_de_proceso';
    
    v_anno_tr := to_number(substr(:b_mes_anno_proceso, 3,4));-- solo el anio
    v_mes_proc := to_char(substr(:b_mes_anno_proceso, 1,2)); -- mes
    
    -- empieza en el 10 
    v_contador_id := 5;
    
    -- para el loop
    select min(id_cli), max(id_cli)
    into v_primer_id, v_ultimo_id
    from cliente;    
    
    for i in v_primer_id .. v_ultimo_id loop
    
        begin 
            
            -- select para el nombre y rut
            select id_cli, pnombre_cli, appaterno_cli, apmaterno_cli, numrun_cli
            into v_id_cli ,v_nombre, v_ap_paterno, v_ap_materno, v_numrut_cli 
            from cliente
            where id_cli = i;
            
            --renta, comuna, tipo cliente
            select renta, id_comuna, id_tipo_cli
            into v_renta, v_comuna_cli, v_tipo_cli
            from cliente
            where id_cli = i;
            
            -- calcular edad
            select floor(months_between(sysdate, fecha_nac_cli)/ 12)
            into v_edad
            from cliente
            where id_cli = i;
            
            --correo del cliente
            
            select lower(appaterno_cli || v_edad || '*' || substr(pnombre_cli, 1,1) ||
            to_char(fecha_nac_cli, 'DD') || v_mes_proc || '@LogiCarg.cl')
            into v_correo_completo
            from cliente
            where id_cli = i;
            
             
            
            case
                --regla B
                --se verifica que la renta sea mayor a 800.000 ademas de incluir
                -- que el cliente no esten en las comunas id 80,84,85
                when v_renta > 800000 and v_comuna_cli not in (80,84,85)then
                    
                    -- contador para el idc de la tabla detalle_de_cliente
                    v_contador_id := v_contador_id + 5;
                    --verificar cantidad de clientes afectados con las condiciones
                    v_contador_clientes := v_contador_clientes + 1;
                    --se calcula el 3% de la renta total y se interta en la tabla correspondiente
                    v_puntaje :=  round(v_renta * 0.03, 0); --3%
                    
                    /*
                    se insertan los datos en orden segun la tabla detalle_de_clientes.
                    En el ultimo value de periodo se hace un to char con to date para
                    agregar la / para la validacion y apreciacion de la fecha mes y anio,
                    */
                    insert into detalle_de_clientes (idc, rut, cliente, edad, puntaje, correo_corp, periodo)
                    values (v_contador_id,
                    v_numrut_cli,
                    v_ap_paterno || ' ' || v_ap_materno || ' ' || v_nombre,
                    v_edad,
                    v_puntaje,
                    v_correo_completo,
                    to_char(to_date(:b_mes_anno_proceso, 'mmyyyy'), 'mm/yyyy')
                    );
                    
                
                -- regla C
                /*
                con la variable tipo cliente se verifica que tipo de cliente es
                (vip o internacional).
                pero aca se calcula el puntaje multiplicando la edad por 30 para 
                la asiganacion.
                */
                when v_tipo_cli in ('B', 'D') then
                
                    v_contador_clientes := v_contador_clientes + 1;
                    v_contador_id := v_contador_id + 5;
                    v_puntaje := round(v_edad * 30, 0);
                     
                    insert into detalle_de_clientes (idc, rut, cliente, edad, puntaje, correo_corp, periodo) --insertar nombre completo
                    values (v_contador_id,
                    v_numrut_cli,
                    v_ap_paterno || ' ' || v_ap_materno || ' ' || v_nombre,
                    v_edad,
                    v_puntaje,
                    v_correo_completo,
                    to_char(to_date(:b_mes_anno_proceso, 'mmyyyy'), 'mm/yyyy')
                    );
                    
                    
                else -- regla D    
                    /*
                    aca se agrega un begin para el funcionamiento del select para
                    tabla tramo_edad.
                    se hace una comparacion con la edad v_edad y los tramos de edad de la
                    tabla, y ademas de pedir el anio para confirmacion de la fila con anno_vig
                    y v_anno_tr.
                    */
                    begin 
                        -- tramos edad para regla D
                        select sec_tramo_edad, anno_vig, tramo_inf, tramo_sup, porcentaje
                        into v_id_tramo, v_anno_vig, v_tr_inf, v_tr_sup, v_porcentaje_tr
                        from tramo_edad
                        where v_edad between tramo_inf and tramo_sup
                        and anno_vig = v_anno_tr;
                        
                        v_contador_clientes := v_contador_clientes + 1;
                        v_contador_id := v_contador_id + 5;
                        
                        v_puntaje := round(v_renta * (v_porcentaje_tr/ 100));
                        
                        insert into detalle_de_clientes (idc, rut, cliente, edad, puntaje, correo_corp, periodo)
                        values (v_contador_id,
                        v_numrut_cli,
                        v_ap_paterno || ' ' || v_ap_materno || ' ' || v_nombre,
                        v_edad,
                        v_puntaje,
                        v_correo_completo,
                        to_char(to_date(:b_mes_anno_proceso, 'mmyyyy'), 'mm/yyyy')
                        );
                        
                    exception
                        when NO_DATA_FOUND then
                         /*
                         para seguir el loop si un cliente no llegara a cumplir nada de la tabla
                         */
                            null;
                    end;
                                
            end case;      
            
            
        exception
            when NO_DATA_FOUND then
            /*
            continuar la verificacion de los id, independientemente el numero que sea,
            o si no existiera un id continuo al numero siguente.
            */
                null;
        end;
    end loop;
     -- mostrar datos total clientes verificados.   
    dbms_output.put_line('Procesando clientes...');
    dbms_output.put_line('Proceso finalizado exitosamente');
    dbms_output.put_line('Se procesaron: ' || v_contador_clientes || ' clientes');
    
    commit; --guardar datos
    
    exception
        when others then
            dbms_output.put_line('proceso finalizado con Errores - Deshaciendo transacciones');
            rollback; -- si se presenta algun error extrano.
 
    
end;







