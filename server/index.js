import app from './app.js';

// Local development only. On Vercel, api/index.js is the serverless entry.
const port = process.env.PORT || 4242;
app.listen(port, () => {
  console.log('Delhi Nights payment server listening on port ' + port);
});
