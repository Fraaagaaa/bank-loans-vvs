// Miguel Fraga Pico
// Jorge Mera Hermida
#define N 3
#ifndef CAP // Usar -DCAP=x para asignar el capital a x
#define CAP 10
#endif
short max[N] = {2,4,3};     // Maximum money needed by each client
short loan[N] = 0;          // Current amount lent to each client
short cash = CAP;           // Money in the bank (initially, the capital CAP)

inline requestLoan()
{
    short request;
    select(request : 1 .. (max[_pid] - loan[_pid]));

    req: printf("C%d requests %d.   %d:[%d,%d,%d]\n", _pid, request, cash, loan[0], loan[1], loan[2]);

    atomic
    {
        // Espera a que haya dinero suficiente para prestar
        // El resto de procesos pueden seguir ejecutándose mientras tanto
        cash >= request ->
        cash = cash - request;
        loan[_pid] = loan[_pid] + request;

        checkCapital();

        printf("C%d got the money %d.   %d:[%d,%d,%d]\n", _pid, request, cash, loan[0], loan[1], loan[2]);
    }
    // con esta etiqueta comprobamos que el cliente ha recibido el dinero solicitado
    // en clientXRequestEventuallyPaid
    payment: skip;
}

inline checkCapital()
{
    assert(cash + loan[0] + loan[1] + loan[2] == CAP);
}


inline returnLoan()
{
    short amount;

    atomic
    {
        amount = loan[_pid];
        cash = cash + amount;
        loan[_pid] = 0;

        checkCapital();

        printf("C%d returns its loan %d.   %d:[%d,%d,%d]\n", _pid, amount, cash, loan[0], loan[1], loan[2]);
    }
}

active [N] proctype Client()
{
    // Spin escoge arbitrariamente entre las opciones disponibles
    do
    :: loan[_pid] < max[_pid] -> requestLoan();
    :: loan[_pid] > 0         -> returnLoan();
    od
}

ltl cashSafety
{
    // [] significa siempre
    [] (cash >= 0 && cash <= CAP)
}

ltl loanSafety
{
    [] (
        (loan[0] >= 0 && loan[0] <= max[0]) &&
        (loan[1] >= 0 && loan[1] <= max[1]) &&
        (loan[2] >= 0 && loan[2] <= max[2])
    )
}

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