# dotnet client side sql join

the most efficient way to transfer big amount of rows from any relational database to somewhere is not to compute everything in database but instead perform simples possible sequential reads from tables

with that cpu usage and traffic on database server will dramaticaly decreate

we had succesfull experience with spark sql, and here is an attempt to do somthing similar with dotnet

here is our domain: we have `Resume` entity which may have zero or infinite `Experiences` and `Educations`

we are reding all three tables in parallel, ordered by resume identifier, from database perspective it is simples possible operation

on our side we have buffers for all of them and whenever we read next row from any table we are checking if we got all required data for next resume and if so call `Push` method

idea here is as simple as following, imagine we have a stream of (where numbers are representing resume identifier):

- resume: 1, 2, 3, 4, 5
- experiences: 2, 2, 4, 5, 5
- education: 1, 2, 2, 5

because we are ordering by resume identifier, while reading each table, we can answer the question if all data for concrete resume was retrieved, e.g. if we jumped from 2 to 4 while reading experiences we can definitely say that we have retvieved all experiences for resume 2

with that in place we can detect when we read all data for concrete resume

and thanks to that we wont utilize too much memory (only holding current ongoing data)

here is an example

[Full example `Program.cs`](Program.cs)

> unfortunately it does not seems to be possible to do it in some kind of usable generic way

[Original dependencies and project settings](dependencies.txt)
