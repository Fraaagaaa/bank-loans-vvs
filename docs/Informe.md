# Bank Loans — Model Checking

## 1. Introducción

El objetivo de esta práctica es modelar y verificar un sistema concurrente de préstamos bancarios mediante Promela y SPIN.

El sistema está compuesto por un banco con un capital inicial y tres clientes que pueden solicitar y devolver préstamos. Se estudiarán las propiedades de ausencia de interbloqueos, seguridad y vivacidad.

## 2. Implementación en Promela

Cada cliente se representa mediante un proceso concurrente de tipo `Client`. Las variables globales `cash`, `loan` y `max` representan el efectivo disponible, los préstamos actuales y los límites de préstamo, respectivamente. Los clientes eligen de forma no determinista entre las operaciones disponibles.

### 2.1. Solicitud de préstamos

Mediante `requestLoan()` y la instrucción `select`, el cliente solicita una cantidad arbitraria entre 1 euro y el importe restante hasta alcanzar su máximo. Si no existe suficiente efectivo, permanece bloqueado hasta que haya dinero disponible.

### 2.2. Devolución de préstamos

Mediante `returnLoan()`, el cliente devuelve la totalidad de su préstamo al banco. Cuando alcanza su límite máximo, esta es su única operación disponible.

### 2.3. Atomicidad de las transferencias

Las transferencias se realizan mediante bloques `atomic` para evitar *race conditions*. Además, después de cada transferencia se comprueba mediante `checkCapital()` y un `assert` que se conserva el capital total del sistema.

## 3. Verificación de interbloqueos
### 3.1. Experimentos realizados

Se ha ejecutado el verificador SPIN para distintos valores de `CAP`, desactivando las propiedades LTL mediante `-DNOCLAIM` y estableciendo una profundidad máxima de búsqueda de 5.000.000.

$$
\begin{array}{|c|r|r|r|c|c|}
\hline
\textbf{CAP} & \textbf{Estados} & \textbf{Transiciones} &
\textbf{Profundidad} & \textbf{Errores} & \textbf{Deadlock} \\
\hline
10 & 4.724.132 & 12.336.384 & 1.051.903 & 0 & \text{No} \\
9  & 4.724.132 & 12.336.384 & 1.051.903 & 0 & \text{No} \\
8  & 4.679.710 & 12.207.999 & 1.061.545 & 0 & \text{No} \\
7  & 4.518.229 & 11.717.944 & 1.039.628 & 0 & \text{No} \\
6  & 1.009     & 1.079      & 1.183     & 1 & \text{Sí} \\
\hline
\end{array}
$$

### 3.2. Capital máximo con interbloqueo

Los resultados muestran que el mayor capital para el que existe un interbloqueo es `CAP = 6`. Para este valor, SPIN detecta un estado final inválido a una profundidad de 1032. Para valores superiores, la búsqueda finaliza sin detectar errores. Por tanto, se establece `CAP = 7` para los posteriores experimentos de seguridad.

### 3.3. Análisis de la traza del interbloqueo

Para analizar el contraejemplo detectado por SPIN, se reproduce la traza almacenada en `bank.pml.trail` mediante el siguiente comando:

```bash
spin -DCAP=6 -t bank.pml > deadlock_trace.txt
```

Al reproducir la traza generada por SPIN para `CAP = 6`, se observa que, tras 1183 pasos de ejecución, el sistema alcanza el estado `cash = 0` y `loan = [1, 3, 2]`, en el que los tres clientes solicitan una unidad monetaria adicional. Sin embargo, el banco no dispone de efectivo suficiente para satisfacer ninguna de las solicitudes, por lo que los tres procesos permanecen bloqueados en la condición `cash >= request`, sin posibilidad de devolver sus préstamos al haber iniciado una nueva solicitud. Por tanto, ninguna transición puede ejecutarse, produciéndose un interbloqueo global que SPIN detecta como un estado final inválido.

## 4. Verificación de seguridad

Para verificar las propiedades de seguridad del sistema se establece `CAP = 7`, correspondiente al menor capital que garantiza la ausencia de interbloqueos.

### 4.1. Límites del efectivo disponible

Se define la propiedad LTL `cashSafety` para comprobar que el efectivo disponible en el banco se mantiene siempre entre cero y el capital inicial.

```c
ltl cashSafety
{
    [] (cash >= 0 && cash <= CAP)
}
```

### 4.2. Límites de los préstamos

Se define la propiedad LTL `loanSafety` para comprobar que el préstamo de cada cliente es siempre no negativo y no supera su límite máximo.

```c
ltl loanSafety
{
    [] (
        (loan[0] >= 0 && loan[0] <= max[0]) &&
        (loan[1] >= 0 && loan[1] <= max[1]) &&
        (loan[2] >= 0 && loan[2] <= max[2])
    )
}
```

### 4.3. Conservación del capital

Mediante la función `checkCapital()` se comprueba, utilizando una aserción después de cada transferencia, que la suma del efectivo disponible y los préstamos concedidos coincide con el capital inicial.

```c
inline checkCapital()
{
    assert(cash + loan[0] + loan[1] + loan[2] == CAP);
}
```

Esta propiedad ya ha sido verificada satisfactoriamente durante los experimentos del apartado anterior para `CAP = 7`, al no detectarse ninguna violación de las aserciones.

### 4.4. Resultados de la verificación

Se han verificado las propiedades LTL `cashSafety` y `loanSafety` para `CAP = 7`, estableciendo una profundidad máxima de búsqueda de 5.000.000.

$$
\begin{array}{|l|r|r|r|c|}
\hline
\textbf{Propiedad} & \textbf{Estados} & \textbf{Transiciones} &
\textbf{Profundidad} & \textbf{Errores} \\
\hline
cashSafety & 4.538.972 & 11.824.626 & 1.932.541 & 0 \\
loanSafety & 4.538.972 & 11.824.626 & 1.932.541 & 0 \\
\hline
\end{array}
$$

En ambos casos, SPIN completa la exploración del espacio de estados sin detectar errores. Estos resultados, junto con la verificación de las aserciones realizada en el apartado anterior, permiten garantizar que el sistema satisface las tres propiedades de seguridad para `CAP = 7`.


## 5. Verificación de vivacidad

### 5.1. Ausencia de inanición

Para comprobar la ausencia de inanición se definen tres propiedades LTL que verifican que toda solicitud de préstamo acaba siendo atendida.

```c
ltl client0RequestEventuallyPaid
{
    [] (Client[0]@req -> <> Client[0]@payment)
}

ltl client1RequestEventuallyPaid
{
    [] (Client[1]@req -> <> Client[1]@payment)
}

ltl client2RequestEventuallyPaid
{
    [] (Client[2]@req -> <> Client[2]@payment)
}
```

### 5.2. Resultados de la verificación

Se han verificado las tres propiedades LTL para `CAP = 7`, estableciendo una profundidad máxima de búsqueda de 5.000.000 y sin aplicar restricciones de equidad.
```bash
spin -DCAP=7 -a bank.pml
gcc -o pan pan.c

./pan -a -N client0RequestEventuallyPaid -m5000000
mv bank.pml.trail client0.trail
./pan -a -N client1RequestEventuallyPaid -m5000000
mv bank.pml.trail client1.trail
./pan -a -N client2RequestEventuallyPaid -m5000000
mv bank.pml.trail client2.trail
```

Al aparecer `acceptance cycle` y `errors: 1`, SPIN ha encontrado un contraejemplo que demuestra que la propiedad de vivacidad no se cumple.

$$
\begin{array}{|c|r|r|r|c|}
\hline
\textbf{Cliente} & \textbf{Estados} & \textbf{Transiciones} &
\textbf{Profundidad} & \textbf{Errores} \\
\hline
C_0 & 1.630 & 1.767 & 3.568 & 1 \\
C_1 & 86    & 90    & 186   & 1 \\
C_2 & 100   & 100   & 122   & 1 \\
\hline
\end{array}
$$

SPIN detecta un ciclo de aceptación para cada una de las propiedades, demostrando que el sistema no garantiza la ausencia de inanición. Por tanto, aunque el sistema está libre de interbloqueos para `CAP = 7`, existen ejecuciones en las que un cliente puede permanecer indefinidamente sin recibir el préstamo solicitado.

### 5.3. Análisis de contraejemplos

Tras verificar cada propiedad LTL, se almacena el archivo `.trail` generado por SPIN de forma independiente para cada cliente. Posteriormente, se reproducen las trazas mediante los siguientes comandos:

```bash
spin -DCAP=7 -t -k client0.trail bank.pml > client0_trace.txt
spin -DCAP=7 -t -k client1.trail bank.pml > client1_trace.txt
spin -DCAP=7 -t -k client2.trail bank.pml > client2_trace.txt
```

Al analizar las trazas, se identifica el comienzo de los ciclos de aceptación mediante el mensaje `START OF CYCLE`. Se observa que estos ciclos se producen cuando un cliente monopoliza la ejecución, solicitando y devolviendo préstamos indefinidamente, mientras otro cliente no alcanza la etiqueta `payment`.

En los contraejemplos de los clientes 0 y 1, es el cliente 2 quien monopoliza la ejecución, mientras que en el contraejemplo del cliente 2 es el cliente 1.

Estas situaciones se producen debido a la ausencia de garantías de equidad en la planificación de los procesos. Por tanto, aunque el sistema continúa ejecutándose y conserva sus propiedades de seguridad, no garantiza que todas las solicitudes sean atendidas.

## 6. Conclusiones

Mediante SPIN se ha comprobado que el mayor capital inicial para el que puede producirse un interbloqueo es `CAP = 6`.

Para `CAP = 7`, el sistema satisface las tres propiedades de seguridad: los límites del efectivo disponible, los límites de los préstamos y la conservación del capital.

Sin embargo, las propiedades de vivacidad no se satisfacen, ya que existen ejecuciones en las que un cliente puede sufrir inanición.

Por tanto, se concluye que la ausencia de interbloqueos no implica necesariamente la ausencia de inanición.