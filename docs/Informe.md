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