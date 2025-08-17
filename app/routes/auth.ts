import express, {Request, Response, Router } from 'express';

export const authRouter = Router();

authRouter.post('/login', (req: Request, res: Response) => {
  const {name} = req.body
  res.json({
    data: name ,
    message: 'Login successful',
  })
});

authRouter.post('/register', (req: Request, res: Response) => {
  res.json({
    message: 'Registration successful',
    user: {
      id: 2,
      email: 'newuser@example.com'
    }
  })
});
